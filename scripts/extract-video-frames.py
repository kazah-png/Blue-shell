#!/usr/bin/env python3
"""Extract selected decoded frames from local media with auditable PTS and a gallery."""

import argparse
import csv
from fractions import Fraction
from html import escape
import importlib.util
import json
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile


SPEC = importlib.util.spec_from_file_location("video_probe", Path(__file__).with_name("probe-video.py"))
probe = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(probe)


def validate_selection(indices, frame_count=None):
    if not 1 <= len(indices) <= 24:
        raise ValueError("Select between one and 24 frames per review bundle.")
    if any(type(index) is not int or index < 0 for index in indices):
        raise ValueError("Frame indices must be nonnegative integers.")
    if any(right <= left for left, right in zip(indices, indices[1:])):
        raise ValueError("Frame indices must be unique and strictly increasing.")
    if frame_count is not None and indices[-1] >= frame_count:
        raise ValueError("Selected frame index lies outside the decoded source.")


def verify_decoded_pts(log, expected, time_base):
    bases = re.findall(r"config in time_base:\s*(\d+/\d+)", log)
    samples = re.findall(r"\bn:\s*(\d+)\s+pts:\s*(-?\d+)\s+pts_time:", log)
    if not bases or any(Fraction(value) != time_base for value in bases):
        raise ValueError("Extraction time base differs from the timing index.")
    if [(int(n), int(pts)) for n, pts in samples] != list(enumerate(expected)):
        raise ValueError("Extracted frame timestamps do not match the selected index rows.")


def png_dimensions(path):
    with path.open("rb") as image:
        header = image.read(24)
    if len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError("Decoder output is not a PNG image.")
    return struct.unpack(">II", header[16:24])


def gallery_html(source_id, records, synthetic):
    label = "Synthetic fixture — not gameplay" if synthetic else "Unreviewed local source — not calibrated"
    cards = []
    for row in records:
        caption = f"Frame {row['frame_index']} · source PTS {row['pts_s']} s"
        cards.append('<figure><a href="' + row["file"] + '"><img src="' + row["file"]
                     + '" alt="' + escape(caption, quote=True) + '"></a><figcaption>'
                     + escape(caption) + '</figcaption></figure>')
    return ('<!doctype html><html lang="en"><meta charset="utf-8">'
            '<meta name="viewport" content="width=device-width, initial-scale=1">'
            '<title>Decoded frame review</title><style>'
            'body{background:#071a36;color:#d7f2ff;font:16px system-ui;margin:2rem auto;max-width:1100px;padding:0 1rem}'
            'main{display:grid;grid-template-columns:repeat(auto-fit,minmax(240px,1fr));gap:1rem}'
            'figure{margin:0;padding:1rem;background:#102c49;border-radius:12px}'
            'img{width:100%;height:auto;display:block}figcaption{margin-top:.7rem}a{color:#ffcf5c}'
            '</style><h1>Decoded frame review</h1><p>' + escape(source_id) + '</p><p>' + label
            + '</p><p>Source presentation time is not game time. Images retain decoded pixel geometry; '
            'rotation and pixel-aspect display corrections are disabled. Click an image for its full resolution.</p>'
            '<main>' + ''.join(cards) + '</main><p>No shell positions, event labels, or calibration are inferred.</p></html>\n')


def run_extraction(source, destination, source_id, indices, ffmpeg="ffmpeg", ffprobe="ffprobe", synthetic=False):
    validate_selection(indices)
    source = source.resolve(strict=True)
    if destination.exists():
        raise ValueError("Output directory already exists; choose a fresh directory.")
    with tempfile.TemporaryDirectory(prefix="blue-shell-frames-") as temporary:
        bundle = Path(temporary) / "bundle"
        timing = probe.run_probe(source, bundle, source_id, ffprobe, synthetic)
        validate_selection(indices, timing["frame_count"])
        with (bundle / "frames.csv").open(newline="", encoding="utf-8") as table:
            rows = list(csv.DictReader(table))
        selected = [rows[index] for index in indices]
        images = bundle / "images"
        images.mkdir()
        selection = "+".join(f"eq(n\\,{index})" for index in indices)
        input_options = ["-hide_banner", "-nostdin", "-loglevel", "level+info", "-xerror", "-n",
                         "-copyts", "-noautorotate"]
        output_options = ["-map", f"0:{timing['stream']['index']}", "-vf", "select=" + selection + ",showinfo",
                          "-fps_mode", "passthrough", "-c:v", "png", "-pix_fmt", "rgb24", "-threads", "1",
                          "-start_number", "0"]
        result = subprocess.run([ffmpeg, *input_options, "-i", str(source), *output_options,
                                 str(images / "%06d.png")], capture_output=True, text=True,
                                encoding="utf-8", check=True, timeout=180)
        if re.search(r"\[(?:error|fatal|panic)\]", result.stderr):
            raise ValueError("Decoder reported an extraction error.")
        verify_decoded_pts(result.stderr, [int(row["pts"]) for row in selected],
                           Fraction(timing["stream"]["time_base"]))
        if len(list(images.glob("*.png"))) != len(selected):
            raise ValueError("Extracted image count differs from the selection.")
        records = []
        for ordinal, row in enumerate(selected):
            image = images / f"{ordinal:06d}.png"
            if png_dimensions(image) != (timing["stream"]["width"], timing["stream"]["height"]):
                raise ValueError("PNG dimensions differ from the decoded source geometry.")
            records.append({"file": f"images/{ordinal:06d}.png", "frame_index": int(row["frame_index"]),
                            "pts": int(row["pts"]), "pts_s": row["pts_s"], "elapsed_s": row["elapsed_s"],
                            "png_sha256": probe.sha256_file(image)})
        if probe.sha256_file(source) != timing["source_sha256"]:
            raise ValueError("Source file changed during frame extraction.")
        version = subprocess.run([ffmpeg, "-version"], capture_output=True, text=True,
                                 encoding="utf-8", check=True, timeout=10).stdout.splitlines()[0]
        manifest = {
            "schema_version": 1, "source_id": source_id, "source_sha256": timing["source_sha256"],
            "timing_manifest_sha256": probe.sha256_file(bundle / "manifest.json"),
            "script_sha256": probe.sha256_file(Path(__file__)), "ffmpeg_version": version,
            "ffmpeg_input_options": input_options, "ffmpeg_output_options": output_options,
            "time_base": timing["stream"]["time_base"], "source_kind": timing["source_kind"],
            "inspection_status": "extracted_pending_visual_review", "game_time_calibrated": False,
            "spatially_calibrated": False, "coordinate_system": "decoded image pixels; top-left origin",
            "image_conversion": "RGB24 PNG; no crop, resize, autorotation, or sample-aspect correction",
            "limits": "PNG colour conversion is not a lossless copy of source pixel samples. No tracking or event detection. Review reuse rights before publishing images.",
            "frames": records,
        }
        (bundle / "extraction.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        (bundle / "gallery.html").write_text(gallery_html(source_id, records, synthetic), encoding="utf-8")
        # A new directory is required; copytree never merges with existing user data.
        shutil.copytree(bundle, destination)
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source-id", required=True)
    parser.add_argument("--frames", type=int, nargs="+", required=True, help="Increasing zero-based decoded indices (maximum 24).")
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--ffprobe", default="ffprobe")
    parser.add_argument("--synthetic", action="store_true", help="Label a generated test clip, not gameplay.")
    args = parser.parse_args()
    try:
        result = run_extraction(args.video, args.output, args.source_id, args.frames,
                                args.ffmpeg, args.ffprobe, args.synthetic)
    except (OSError, ValueError, KeyError, ZeroDivisionError, subprocess.SubprocessError) as error:
        print("Frame extraction failed: " + str(error), file=sys.stderr)
        return 1
    print(f"Extracted {len(result['frames'])} frames; open gallery.html for visual review.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
