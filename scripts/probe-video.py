#!/usr/bin/env python3
"""Index local video presentation timestamps; never infer game time or positions."""

import argparse
import csv
from decimal import Decimal, localcontext
from fractions import Fraction
import hashlib
from html import escape
import json
import math
from pathlib import Path
import struct
import subprocess
import sys


STREAM_FIELDS = ("index", "codec_name", "width", "height", "time_base",
                 "avg_frame_rate", "r_frame_rate", "sample_aspect_ratio")
PROBE_OPTIONS = [
    "-v", "error", "-select_streams", "V:0", "-show_frames", "-show_streams",
    "-show_entries", "stream=" + ",".join(STREAM_FIELDS)
    + ":frame=stream_index,pts,width,height", "-of", "json",
]


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def decimal_time(value):
    with localcontext() as context:
        context.prec = 30
        return str(Decimal(value.numerator) / Decimal(value.denominator))


def png_dimensions(path):
    """Read PNG signature/IHDR geometry only; this does not validate pixel data."""
    with path.open("rb") as image:
        header = image.read(24)
    if (len(header) != 24 or header[:8] != b"\x89PNG\r\n\x1a\n"
            or header[8:16] != b"\x00\x00\x00\x0dIHDR"):
        raise ValueError("Expected a PNG signature and IHDR header.")
    dimensions = struct.unpack(">II", header[16:24])
    if min(dimensions) <= 0:
        raise ValueError("PNG dimensions must be positive.")
    return dimensions


def decode_timing(document):
    streams = document.get("streams", [])
    if len(streams) != 1:
        raise ValueError("Exactly one selected video stream is required.")
    stream = {key: streams[0][key] for key in STREAM_FIELDS if key in streams[0]}
    width, height = stream["width"], stream["height"]
    if not isinstance(width, int) or not isinstance(height, int) or min(width, height) <= 0:
        raise ValueError("Decoded image dimensions must be positive integers.")
    time_base = Fraction(stream["time_base"])
    if time_base <= 0:
        raise ValueError("A positive rational time base is required.")
    frames = document.get("frames", [])
    if not frames:
        raise ValueError("No decoded video frames were returned.")
    timestamps = []
    for frame in frames:
        if (frame.get("width"), frame.get("height")) != (width, height):
            raise ValueError("Changing frame dimensions require separate capture segments.")
        if frame.get("stream_index") != stream["index"]:
            raise ValueError("Decoded frames must belong to the selected stream.")
        pts = frame.get("pts")
        if type(pts) is not int:
            raise ValueError("Every decoded frame needs an integer PTS; no rate-based fallback is used.")
        if timestamps and pts <= timestamps[-1]:
            raise ValueError("Presentation timestamps must increase strictly; inspect this source separately.")
        timestamps.append(pts)
    return stream, time_base, timestamps


def timing_svg(source_id, time_base, timestamps):
    intervals = [float((right - left) * time_base * 1000)
                 for left, right in zip(timestamps, timestamps[1:])]
    if any(not math.isfinite(value) or value <= 0 for value in intervals):
        raise ValueError("Frame intervals cannot be represented as finite positive milliseconds.")
    top = max(intervals, default=1)
    elements = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 640 360" role="img" aria-labelledby="title desc">',
        '<title id="title">Source frame timing: ' + escape(source_id) + '</title>',
        '<desc id="desc">Decoded presentation intervals, not game time. Equal intervals do not rule out repeated images or editing.</desc>',
        '<rect width="640" height="360" fill="#071a36"/>',
        '<g fill="#d7f2ff" font-family="sans-serif" font-size="12">',
        '<text x="320" y="24" text-anchor="middle">Decoded source timing (not game time)</text>',
        '<text x="16" y="45">delta PTS (ms)</text>',
        '<text x="320" y="330" text-anchor="middle">Decoded frame index (interval ends here)</text>',
        '<text x="320" y="350" text-anchor="middle">Equal spacing does not establish unique game frames.</text>',
        '</g><path d="M72 55V290H610" fill="none" stroke="#9bdcff"/>',
    ]
    if not intervals:
        elements.append('<text x="320" y="175" text-anchor="middle" fill="#d7f2ff">One frame: no interval available</text>')
    else:
        for fraction in (0, 0.5, 1):
            y = 282 - fraction * 210
            elements.append(f'<path d="M72 {y}H610" stroke="#24415e"/>')
            elements.append(f'<text x="66" y="{y + 4}" text-anchor="end" fill="#d7f2ff" font-size="12">{top * fraction:.4g}</text>')
        for index, interval in enumerate(intervals, 1):
            x = 88 + (index - 1) / max(1, len(intervals) - 1) * 504
            y = 282 - interval / top * 210
            elements.append(f'<circle cx="{x:.6f}" cy="{y:.6f}" r="3" fill="#ffcf5c"><title>Frame {index}: {interval:.9g} ms</title></circle>')
        elements.append('<text x="88" y="308" text-anchor="middle" fill="#d7f2ff" font-size="12">1</text>')
        if len(intervals) > 1:
            elements.append(f'<text x="592" y="308" text-anchor="middle" fill="#d7f2ff" font-size="12">{len(intervals)}</text>')
    return "\n".join(elements + ["</svg>", ""])


def run_probe(source, destination, source_id, ffprobe="ffprobe", synthetic=False):
    source = source.resolve(strict=True)
    if not source.is_file():
        raise ValueError("Input must be an existing local video file.")
    if destination.exists():
        raise ValueError("Output directory already exists; choose a fresh directory.")
    if not source_id.strip():
        raise ValueError("Source identifier must not be blank.")
    digest = sha256_file(source)
    result = subprocess.run([ffprobe, *PROBE_OPTIONS, str(source)], capture_output=True,
                            text=True, encoding="utf-8", check=True, timeout=180)
    if result.stderr.strip():
        raise ValueError("Decoder reported errors; no timing bundle was admitted.")
    stream, time_base, timestamps = decode_timing(json.loads(result.stdout))
    figure = timing_svg(source_id, time_base, timestamps)
    version = subprocess.run([ffprobe, "-version"], capture_output=True, text=True,
                             encoding="utf-8", check=True, timeout=10).stdout.splitlines()[0]
    if sha256_file(source) != digest:
        raise ValueError("Source file changed while it was being indexed.")
    manifest = {
        "schema_version": 1, "source_id": source_id, "source_filename": source.name,
        "source_sha256": digest, "script_sha256": sha256_file(Path(__file__)),
        "source_kind": "synthetic" if synthetic else "unreviewed_local_video",
        "inspection_status": "timing_index_only", "game_time_calibrated": False,
        "spatially_calibrated": False, "ffprobe_version": version,
        "ffprobe_options": PROBE_OPTIONS, "stream": stream,
        "frame_count": len(timestamps), "first_pts": timestamps[0],
        "last_pts": timestamps[-1], "timestamp_basis": "integer PTS multiplied by stream time_base",
        "elapsed_origin": "first decoded frame PTS; not necessarily an event start",
        "limits": "No cut, repeated-image, retiming, camera, or shell detection. No source frames redistributed.",
    }
    destination.mkdir(parents=True, exist_ok=False)
    with (destination / "frames.csv").open("w", newline="", encoding="utf-8") as target:
        writer = csv.writer(target, lineterminator="\n")
        writer.writerow(["source_id", "frame_index", "pts", "pts_s", "elapsed_s", "delta_pts_s"])
        for index, pts in enumerate(timestamps):
            delta = "" if index == 0 else decimal_time((pts - timestamps[index - 1]) * time_base)
            writer.writerow([source_id, index, pts, decimal_time(pts * time_base),
                             decimal_time((pts - timestamps[0]) * time_base), delta])
    (destination / "timing.svg").write_text(figure, encoding="utf-8")
    manifest["artifact_sha256"] = {
        name: sha256_file(destination / name) for name in ("frames.csv", "timing.svg")
    }
    (destination / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source-id", required=True)
    parser.add_argument("--ffprobe", default="ffprobe")
    parser.add_argument("--synthetic", action="store_true", help="Label a generated test clip, not gameplay.")
    args = parser.parse_args()
    try:
        manifest = run_probe(args.video, args.output, args.source_id, args.ffprobe, args.synthetic)
    except (OSError, ValueError, KeyError, ZeroDivisionError, subprocess.SubprocessError) as error:
        print("Video timing extraction failed: " + str(error), file=sys.stderr)
        return 1
    print(f"Indexed {manifest['frame_count']} frames; wrote frames.csv, timing.svg, and manifest.json.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
