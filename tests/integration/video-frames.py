"""Check selected images against full decoding, including variable and offset PTS."""

from fractions import Fraction
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "extract-video-frames.py"
SPEC = importlib.util.spec_from_file_location("video_frames", SCRIPT)
frames = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(frames)
ARTIFACT_DIR = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else None


class VideoFrameTests(unittest.TestCase):
    def test_selection_rejects_ambiguous_indices(self):
        for indices in ([], [-1], [True], [0, 0], [3, 1], list(range(25)), [10]):
            with self.subTest(indices=indices), self.assertRaises(ValueError):
                frames.validate_selection(indices, 10)

    def test_timestamp_cross_check(self):
        log = "config in time_base: 1/1000\nn: 0 pts: -100 pts_time: -0.1\nn: 1 pts: 250 pts_time: 0.25"
        frames.verify_decoded_pts(log, [-100, 250], Fraction(1, 1000))
        for changed in ("", log.replace("250 pts", "251 pts"), log.replace("1/1000", "1/25"),
                        log.replace("n: 1", "n: 2"), log + "\nn: 2 pts: 400 pts_time: 0.4"):
            with self.subTest(log=changed), self.assertRaises(ValueError):
                frames.verify_decoded_pts(changed, [-100, 250], Fraction(1, 1000))

    def test_variable_timing_images_and_cli(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            source = folder / "synthetic-variable.mkv"
            generation = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
                          "testsrc2=size=160x90:rate=5:duration=2", "-vf",
                          "settb=1/1000,setpts=1000+100*N+50*N*N", "-fps_mode", "passthrough",
                          "-enc_time_base", "1:1000", "-c:v", "ffv1", str(source)]
            subprocess.run(generation, check=True, capture_output=True, timeout=30)
            destination = ARTIFACT_DIR or folder / "bundle"
            source_id = 'synthetic<&"-frames'
            cli = [sys.executable, str(SCRIPT), str(source), str(destination), "--source-id", source_id,
                   "--synthetic", "--frames", "0", "3", "9"]
            result = subprocess.run(cli, capture_output=True, text=True, timeout=90)
            self.assertEqual(result.returncode, 0, result.stderr)
            manifest = json.loads((destination / "extraction.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["inspection_status"], "extracted_pending_visual_review")
            self.assertFalse(manifest["game_time_calibrated"])
            self.assertEqual(manifest["source_kind"], "synthetic")
            self.assertEqual(manifest["source_sha256"], frames.probe.sha256_file(source))
            self.assertEqual(manifest["timing_manifest_sha256"], frames.probe.sha256_file(destination / "manifest.json"))
            selected = manifest["frames"]
            self.assertEqual([row["frame_index"] for row in selected], [0, 3, 9])
            self.assertEqual([Fraction(row["pts_s"]) for row in selected], [Fraction(1), Fraction(7, 4), Fraction(119, 20)])
            self.assertEqual([Fraction(row["elapsed_s"]) for row in selected], [Fraction(0), Fraction(3, 4), Fraction(99, 20)])

            # Independently decode every image, then compare the selected raw RGB slices.
            def rgb(path):
                return subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-noautorotate",
                                       "-i", str(path), "-map", "0:v:0", "-fps_mode", "passthrough",
                                       "-f", "rawvideo", "-pix_fmt", "rgb24", "-threads", "1", "pipe:1"],
                                      capture_output=True, check=True, timeout=30).stdout

            decoded = rgb(source)
            size = 160 * 90 * 3
            self.assertEqual(len(decoded), 10 * size)
            for row in selected:
                image = destination / row["file"]
                index = row["frame_index"]
                self.assertEqual(rgb(image), decoded[index * size:(index + 1) * size])
                self.assertEqual(row["png_sha256"], frames.probe.sha256_file(image))
            gallery = (destination / "gallery.html").read_text(encoding="utf-8")
            self.assertIn('synthetic&lt;&amp;&quot;-frames', gallery)
            self.assertIn("Synthetic fixture", gallery)
            self.assertEqual(gallery.count("<figure>"), 3)
            for row in selected:
                self.assertIn('src="' + row["file"] + '"', gallery)
            verification_cli = [sys.executable, str(ROOT / "scripts" / "verify-video-bundle.py"),
                                str(source), str(destination), "--source-id", source_id, "--with-images"]
            verified = subprocess.run(verification_cli, capture_output=True, text=True, timeout=30)
            self.assertEqual(verified.returncode, 0, verified.stderr)
            report = json.loads(verified.stdout)
            self.assertEqual(report["frame_count"], 10)
            self.assertEqual(report["images_checked"], 3)
            self.assertIn("PNG header dimensions against recorded source geometry", report["checks"])

            def rejects_bundle(reason=None):
                failed = subprocess.run(verification_cli, capture_output=True, text=True, timeout=30)
                self.assertNotEqual(failed.returncode, 0)
                self.assertEqual(failed.stdout, "")
                self.assertIn("Bundle verification failed:", failed.stderr)
                if reason:
                    self.assertIn(reason, failed.stderr)

            # File changes must be detected even when the changed image remains readable.
            for path in (source, destination / "frames.csv", destination / "timing.svg",
                         destination / selected[0]["file"], destination / "manifest.json"):
                original = path.read_bytes()
                try:
                    path.write_bytes(original + b"\n")
                    rejects_bundle()
                finally:
                    path.write_bytes(original)
            extraction_path = destination / "extraction.json"
            original = extraction_path.read_bytes()
            image_path = destination / selected[0]["file"]
            original_image = image_path.read_bytes()
            resized = folder / "resized.png"
            subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", str(image_path),
                            "-vf", "scale=80:46", "-frames:v", "1", "-threads", "1", str(resized)],
                           capture_output=True, check=True, timeout=30)
            # Updating a digest must not hide an accidental resize or a non-image replacement.
            try:
                for replacement, reason in ((resized.read_bytes(), "PNG dimensions differ"),
                                            (b"not an image", "PNG signature and IHDR")):
                    image_path.write_bytes(replacement)
                    changed = json.loads(original)
                    changed["frames"][0]["png_sha256"] = frames.probe.sha256_file(image_path)
                    extraction_path.write_text(json.dumps(changed), encoding="utf-8")
                    rejects_bundle(reason)
            finally:
                image_path.write_bytes(original_image)
                extraction_path.write_bytes(original)
            try:
                changed = json.loads(original)
                changed["frames"][0]["frame_index"] = 1
                extraction_path.write_text(json.dumps(changed), encoding="utf-8")
                rejects_bundle()
                changed["frames"][0]["frame_index"] = 0
                changed["frames"][0]["file"] = "../outside.png"
                extraction_path.write_text(json.dumps(changed), encoding="utf-8")
                rejects_bundle()
            finally:
                extraction_path.write_bytes(original)
            timing_path = destination / "manifest.json"
            original = timing_path.read_bytes()
            try:
                for dimension in (0, -1, True, 160.0, "160"):
                    changed = json.loads(original)
                    changed["stream"]["width"] = dimension
                    timing_path.write_text(json.dumps(changed), encoding="utf-8")
                    rejects_bundle("Recorded image dimensions must be positive integers")
                changed = json.loads(original)
                del changed["artifact_sha256"]
                timing_path.write_text(json.dumps(changed), encoding="utf-8")
                rejects_bundle()
                changed = json.loads(original)
                changed["stream"]["time_base"] = "1/2000"
                timing_path.write_text(json.dumps(changed), encoding="utf-8")
                # The CSV checksum still agrees, but its seconds no longer match the rational time base.
                rejects_bundle("recorded rational time base")
            finally:
                timing_path.write_bytes(original)
            wrong_source = subprocess.run(verification_cli[:-2] + ["another-source", "--with-images"],
                                          capture_output=True, text=True, timeout=30)
            self.assertNotEqual(wrong_source.returncode, 0)
            self.assertEqual(wrong_source.stdout, "")
            before = (destination / "extraction.json").read_bytes()
            repeated = subprocess.run(cli, capture_output=True, text=True, timeout=30)
            self.assertNotEqual(repeated.returncode, 0)
            self.assertEqual(repeated.stdout, "")
            self.assertEqual((destination / "extraction.json").read_bytes(), before)
            for indices in (["10"], ["-1"], ["0", "0"], ["3", "0"]):
                invalid = folder / "rejected"
                failed = subprocess.run([sys.executable, str(SCRIPT), str(source), str(invalid),
                                         "--source-id", "invalid", "--frames", *indices],
                                        capture_output=True, text=True, timeout=60)
                self.assertNotEqual(failed.returncode, 0)
                self.assertFalse(invalid.exists())
            if ARTIFACT_DIR:
                (destination / "verification.json").write_text(verified.stdout, encoding="utf-8")
                shutil.copyfile(source, destination / source.name)
                (destination / "fixture-command.txt").write_text(
                    "Synthetic variable-timing fixture, not gameplay.\n"
                    "python tests/integration/video-frames.py NEW_OUTPUT\n"
                    "Indices 0, 3, 9: source seconds 1, 1.75, 5.95; elapsed seconds 0, 0.75, 4.95.\n",
                    encoding="utf-8")


if __name__ == "__main__":
    unittest.main()
