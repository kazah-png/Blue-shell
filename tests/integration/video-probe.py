"""Synthetic and decoded-media checks for the local timing indexer."""

import copy
import csv
from fractions import Fraction
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "probe-video.py"
SPEC = importlib.util.spec_from_file_location("video_probe", SCRIPT)
probe = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(probe)
ARTIFACT_DIR = Path(sys.argv.pop(1)).resolve() if len(sys.argv) > 1 else None


def document(timestamps):
    return {"streams": [{"index": 0, "width": 160, "height": 90, "time_base": "1/1000"}],
            "frames": [{"stream_index": 0, "width": 160, "height": 90, "pts": pts}
                       for pts in timestamps]}


class VideoProbeTests(unittest.TestCase):
    def test_signed_and_variable_timestamps(self):
        _, base, pts = probe.decode_timing(document([-100, 0, 250, 300]))
        self.assertEqual(base, Fraction(1, 1000))
        self.assertEqual(probe.decimal_time(pts[0] * base), "-0.1")
        self.assertEqual([probe.decimal_time((b - a) * base) for a, b in zip(pts, pts[1:])],
                         ["0.1", "0.25", "0.05"])
        svg = ET.fromstring(probe.timing_svg('source<&"', base, pts))
        ns = {"s": "http://www.w3.org/2000/svg"}
        self.assertIn('source<&"', svg.find("s:title", ns).text)
        circles = svg.findall("s:circle", ns)
        self.assertEqual(len(circles), 3)
        for circle in circles:
            self.assertTrue(72 < float(circle.attrib["cx"]) < 610)
            self.assertTrue(55 < float(circle.attrib["cy"]) < 290)
        self.assertIn("One frame", probe.timing_svg("single", base, [0]))

    def test_invalid_timing_is_not_admitted(self):
        cases = [document([]), document([0, 0]), document([200, 100]), document([None]), document([0.5])]
        wrong_size = document([0, 200])
        wrong_size["frames"][1]["width"] = 320
        cases.append(wrong_size)
        wrong_stream = document([0])
        wrong_stream["frames"][0]["stream_index"] = 1
        cases.append(wrong_stream)
        for value in ("0/1", "1/0", "N/A", "-1/1000"):
            invalid = document([0])
            invalid["streams"][0]["time_base"] = value
            cases.append(invalid)
        multiple = document([0])
        multiple["streams"].append(copy.deepcopy(multiple["streams"][0]))
        cases.append(multiple)
        for case in cases:
            with self.subTest(case=case), self.assertRaises((ValueError, ZeroDivisionError)):
                probe.decode_timing(case)

    def test_actual_ffmpeg_decode_and_cli(self):
        with tempfile.TemporaryDirectory() as temporary:
            folder = Path(temporary)
            source = folder / "synthetic.mkv"
            command = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
                       "testsrc2=size=160x90:rate=5:duration=2", "-c:v", "ffv1", str(source)]
            subprocess.run(command, check=True, capture_output=True, timeout=30)
            destination = ARTIFACT_DIR or folder / "bundle"
            cli = [sys.executable, str(SCRIPT), str(source), str(destination),
                   "--source-id", "synthetic-timing-fixture", "--synthetic"]
            result = subprocess.run(cli, capture_output=True, text=True, timeout=60)
            self.assertEqual(result.returncode, 0, result.stderr)
            manifest = json.loads((destination / "manifest.json").read_text(encoding="utf-8"))
            self.assertEqual(manifest["frame_count"], 10)
            self.assertEqual(manifest["source_kind"], "synthetic")
            self.assertFalse(manifest["game_time_calibrated"])
            self.assertEqual(manifest["source_sha256"], hashlib.sha256(source.read_bytes()).hexdigest())
            verified = subprocess.run([sys.executable, str(ROOT / "scripts" / "verify-video-bundle.py"),
                                       str(source), str(destination), "--source-id", "synthetic-timing-fixture"],
                                      capture_output=True, text=True, timeout=30)
            self.assertEqual(verified.returncode, 0, verified.stderr)
            report = json.loads(verified.stdout)
            self.assertEqual(report["frame_count"], 10)
            self.assertEqual(report["images_checked"], 0)
            if ARTIFACT_DIR:
                (destination / "verification.json").write_text(verified.stdout, encoding="utf-8")
            with (destination / "frames.csv").open(newline="", encoding="utf-8") as source_csv:
                rows = list(csv.DictReader(source_csv))
            self.assertEqual(len(rows), 10)
            for index, row in enumerate(rows):
                self.assertEqual(int(row["frame_index"]), index)
                self.assertEqual(Fraction(row["pts_s"]), Fraction(index, 5))
                self.assertEqual(Fraction(row["elapsed_s"]), Fraction(index, 5))
                self.assertEqual(row["delta_pts_s"], "" if index == 0 else "0.2")
            svg = ET.parse(destination / "timing.svg")
            self.assertEqual(len(svg.findall("{http://www.w3.org/2000/svg}circle")), 9)
            before = (destination / "manifest.json").read_bytes()
            repeated = subprocess.run(cli, capture_output=True, text=True, timeout=60)
            self.assertNotEqual(repeated.returncode, 0)
            self.assertEqual(repeated.stdout, "")
            self.assertEqual((destination / "manifest.json").read_bytes(), before)
            missing = subprocess.run([sys.executable, str(SCRIPT), str(folder / "missing.mkv"),
                                      str(folder / "missing-output"), "--source-id", "missing"],
                                     capture_output=True, text=True, timeout=30)
            self.assertNotEqual(missing.returncode, 0)
            self.assertFalse((folder / "missing-output").exists())
            if ARTIFACT_DIR:
                shutil.copyfile(source, destination / "synthetic.mkv")
                (destination / "fixture-command.txt").write_text(
                    "Synthetic test video, not gameplay.\n"
                    "ffmpeg -f lavfi -i testsrc2=size=160x90:rate=5:duration=2 -c:v ffv1 synthetic.mkv\n"
                    "python scripts/probe-video.py synthetic.mkv NEW_OUTPUT --source-id synthetic-timing-fixture --synthetic\n",
                    encoding="utf-8")


if __name__ == "__main__":
    unittest.main()
