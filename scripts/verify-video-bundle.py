#!/usr/bin/env python3
"""Check stored extraction files against a local source and their saved manifests."""

import argparse
import csv
from fractions import Fraction
import importlib.util
import json
from pathlib import Path
import sys


SPEC = importlib.util.spec_from_file_location("video_probe", Path(__file__).with_name("probe-video.py"))
probe = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(probe)
HEADER = ["source_id", "frame_index", "pts", "pts_s", "elapsed_s", "delta_pts_s"]


def bundle_file(bundle, name):
    path = (bundle / name).resolve(strict=True)
    if not path.is_relative_to(bundle) or not path.is_file():
        raise ValueError("Bundle files must remain inside the selected directory.")
    return path


def read_manifest(path):
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict) or value.get("schema_version") != 1:
        raise ValueError("Expected a version 1 manifest object.")
    return value


def check_digest(path, expected):
    if probe.sha256_file(path) != expected:
        raise ValueError("Stored checksum differs for " + path.name + ".")


def verify_bundle(source, bundle, source_id, with_images=False):
    if not source_id.strip():
        raise ValueError("Expected source identifier must not be blank.")
    source = source.resolve(strict=True)
    bundle = bundle.resolve(strict=True)
    manifest_path = bundle_file(bundle, "manifest.json")
    manifest = read_manifest(manifest_path)
    if manifest["source_id"] != source_id:
        raise ValueError("Bundle source identifier differs from the declared source.")
    check_digest(source, manifest["source_sha256"])
    if "artifact_sha256" not in manifest:
        raise ValueError("This older timing bundle has no artifact checksums; regenerate it in a new directory.")
    for name in ("frames.csv", "timing.svg"):
        check_digest(bundle_file(bundle, name), manifest["artifact_sha256"][name])
    time_base = Fraction(manifest["stream"]["time_base"])
    if time_base <= 0:
        raise ValueError("The source time base must be positive.")
    with bundle_file(bundle, "frames.csv").open(newline="", encoding="utf-8") as table:
        reader = csv.reader(table)
        if next(reader, None) != HEADER:
            raise ValueError("Unexpected timing CSV header.")
        rows = list(reader)
    if not rows or len(rows) != manifest["frame_count"] or any(len(row) != 6 for row in rows):
        raise ValueError("Timing table shape or count differs from the manifest.")
    ticks = [int(row[2]) for row in rows]
    if ticks[0] != manifest["first_pts"] or ticks[-1] != manifest["last_pts"]:
        raise ValueError("Timing endpoints differ from the manifest.")
    if any(right <= left for left, right in zip(ticks, ticks[1:])):
        raise ValueError("Timing PTS must increase strictly.")
    for index, (row, pts) in enumerate(zip(rows, ticks)):
        delta = "" if index == 0 else probe.decimal_time((pts - ticks[index - 1]) * time_base)
        expected = [source_id, str(index), str(pts), probe.decimal_time(pts * time_base),
                    probe.decimal_time((pts - ticks[0]) * time_base), delta]
        if row != expected:
            raise ValueError("Timing row differs from the recorded rational time base at frame " + str(index) + ".")
    images_checked = 0
    if with_images:
        geometry = (manifest["stream"]["width"], manifest["stream"]["height"])
        if any(type(size) is not int or size <= 0 for size in geometry):
            raise ValueError("Recorded image dimensions must be positive integers.")
        extraction = read_manifest(bundle_file(bundle, "extraction.json"))
        check_digest(manifest_path, extraction["timing_manifest_sha256"])
        if any(extraction[key] != manifest[key] for key in ("source_id", "source_sha256", "source_kind")):
            raise ValueError("Extraction and timing manifests identify different sources.")
        if extraction["time_base"] != manifest["stream"]["time_base"]:
            raise ValueError("Extraction and timing manifests have different time bases.")
        records = extraction["frames"]
        if not isinstance(records, list) or not 1 <= len(records) <= 24:
            raise ValueError("Expected between one and 24 extracted-image records.")
        previous = -1
        for ordinal, record in enumerate(records):
            index = record["frame_index"]
            if type(index) is not int or not previous < index < len(rows):
                raise ValueError("Extracted indices must increase and exist in the timing table.")
            previous = index
            filename = f"images/{ordinal:06d}.png"
            if record["file"] != filename:
                raise ValueError("Extracted filenames must follow the generated selection order.")
            if (record["pts"], record["pts_s"], record["elapsed_s"]) != (ticks[index], rows[index][3], rows[index][4]):
                raise ValueError("Extracted image timing differs from its source row.")
            image = bundle_file(bundle, filename)
            check_digest(image, record["png_sha256"])
            if probe.png_dimensions(image) != geometry:
                raise ValueError("PNG dimensions differ from the recorded source geometry: " + filename + ".")
            images_checked += 1
    return {
        "schema_version": 1, "verification": "stored_files_consistent", "source_id": source_id,
        "source_sha256": manifest["source_sha256"], "timing_manifest_sha256": probe.sha256_file(manifest_path),
        "verifier_sha256": probe.sha256_file(Path(__file__)),
        "frame_count": len(rows), "images_checked": images_checked,
        "checks": ["source checksum", "timing CSV and SVG checksums", "rational timestamp correspondence"]
                  + (["extraction manifest binding", "selected PNG checksums and timing",
                      "PNG header dimensions against recorded source geometry"] if with_images else []),
        "limits": "No re-decoding, full PNG validation, authenticity assessment, visual review, game-time calibration, or verification of gallery HTML and unrelated extra files.",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", type=Path)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--source-id", required=True, help="Identifier expected from the source register.")
    parser.add_argument("--with-images", action="store_true", help="Require extraction.json and verify every listed PNG.")
    args = parser.parse_args()
    try:
        report = verify_bundle(args.video, args.bundle, args.source_id, args.with_images)
    except (OSError, ValueError, KeyError, TypeError, ZeroDivisionError) as error:
        print("Bundle verification failed: " + str(error), file=sys.stderr)
        return 1
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
