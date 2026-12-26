#!/usr/bin/env python3
"""Render the stored video-source declarations as a compact README status figure."""

import argparse
from html import escape
import json
import math
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets" / "video-evidence.svg"


TEXT_FIELDS = ("source_id", "game", "admission", "inspection_date", "url", "creator")


def unique_json_members(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON member: {key}.")
        result[key] = value
    return result


def reject_nonfinite(value):
    raise ValueError(f"Non-finite JSON number: {value}.")


def finite_float(value):
    number = float(value)
    if not math.isfinite(number):
        reject_nonfinite(value)
    return number


def strict_json(text):
    return json.loads(text, object_pairs_hook=unique_json_members,
                      parse_constant=reject_nonfinite, parse_float=finite_float)


def validate_record(record, label):
    if not isinstance(record, dict):
        raise ValueError(f"{label}: expected a source record object")
    for field in TEXT_FIELDS:
        if not isinstance(record.get(field), str) or not record[field].strip():
            raise ValueError(f"{label}: missing text field {field}")
    count = record.get("numerical_annotations")
    if type(count) is not int or count < 0 or type(record.get("flight_fit_eligible")) is not bool:
        raise ValueError(f"{label}: invalid annotation count or fit declaration")


def load_sources(directory=None):
    sources = []
    seen = set()
    for path in sorted((directory or ROOT / "data" / "sources").glob("*.json")):
        record = strict_json(path.read_text(encoding="utf-8"))
        validate_record(record, path.name)
        if record["source_id"] in seen:
            raise ValueError("Duplicate source identifier: " + record["source_id"])
        seen.add(record["source_id"])
        sources.append(record)
    if not sources:
        raise ValueError("No source records were found.")
    return sources


def render(sources):
    height = 172 + 44 * len(sources)
    total = sum(source["numerical_annotations"] for source in sources)

    def label(x, y, value, colour="#d7f2ff", size=15):
        return f'<text x="{x}" y="{y}" fill="{colour}" font-size="{size}">{escape(str(value))}</text>'

    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 {height}" role="img" aria-labelledby="title desc">',
        '<title id="title">Video evidence register</title>',
        '<desc id="desc">Stored admission declarations and accepted coordinate-row counts, not a trajectory or independent experimental trials.</desc>',
        f'<rect width="960" height="{height}" rx="14" fill="#071a36"/>',
        '<g font-family="sans-serif">',
        label(28, 35, "Video evidence register", size=23),
        label(28, 61, "Declared status from source records; exploratory HUD readings are not coordinate rows.", size=14),
    ]
    columns = [(28, "Source"), (255, "Game"), (425, "Admission"), (662, "Accepted rows"), (825, "Flight fit")]
    parts.extend(label(x, 96, name, "#9bdcff", 14) for x, name in columns)
    for index, record in enumerate(sources):
        top = 108 + 44 * index
        parts.append(f'<rect x="18" y="{top}" width="924" height="39" rx="5" fill="#102c49"/>')
        values = [record["source_id"], record["game"], record["admission"].replace("_", " "),
                  record["numerical_annotations"], "Yes (declared)" if record["flight_fit_eligible"] else "No"]
        for (x, _), value in zip(columns, values):
            parts.append(label(x, top + 25, value, "#ffcf5c" if x == 425 else "#d7f2ff", 14))
    parts += [label(28, height - 33, f"{len(sources)} video-source records | {total} accepted coordinate rows", size=14),
              label(28, height - 13, "Counts do not establish calibration, source authenticity, or independent sample size.", size=13),
              '</g></svg>', '']
    return "\n".join(parts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if the saved figure differs from the source records.")
    args = parser.parse_args()
    try:
        figure = render(load_sources())
        if args.check:
            if not OUTPUT.is_file() or OUTPUT.read_text(encoding="utf-8") != figure:
                raise ValueError("Source overview is stale; run python scripts/source-overview.py and commit the updated SVG.")
            print("Source overview matches the stored records.")
        else:
            with OUTPUT.open("w", encoding="utf-8", newline="\n") as destination:
                destination.write(figure)
            print("Wrote assets/video-evidence.svg.")
    except (OSError, ValueError, KeyError, TypeError, RecursionError, OverflowError) as error:
        print("Source overview failed: " + str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
