#!/usr/bin/env python3
"""Build a new SQLite snapshot and overview from declared video-source records."""

import argparse
from contextlib import closing
import hashlib
import importlib.util
import json
from pathlib import Path
import shutil
import sqlite3
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("source_overview", Path(__file__).with_name("source-overview.py"))
overview = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(overview)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build_catalog(directory, destination, revision="unknown"):
    if destination.exists():
        raise ValueError("Output directory already exists; choose a fresh directory.")
    records = overview.load_sources(directory)
    with tempfile.TemporaryDirectory(prefix="blue-shell-catalog-") as temporary:
        bundle = Path(temporary) / "bundle"
        bundle.mkdir()
        database = bundle / "sources.sqlite"
        metadata = {
            "schema_version": 1, "repository_revision": revision,
            "python_version": sys.version.split()[0], "sqlite_version": sqlite3.sqlite_version,
            "generator_sha256": digest(Path(__file__)),
            "overview_generator_sha256": digest(Path(overview.__file__)),
            "source_count": len(records),
            "accepted_coordinate_rows": sum(record["numerical_annotations"] for record in records),
            "scope": "Declared source records; no new inspection, measurements, calibration or experiment store.",
        }
        with closing(sqlite3.connect(database)) as connection:
            with connection:
                connection.execute("PRAGMA user_version = 1")
                connection.execute("CREATE TABLE metadata (key TEXT PRIMARY KEY NOT NULL, value_json TEXT NOT NULL)")
                connection.execute("""CREATE TABLE sources (
                    source_id TEXT PRIMARY KEY NOT NULL,
                    game TEXT NOT NULL, admission TEXT NOT NULL, inspection_date TEXT NOT NULL,
                    url TEXT NOT NULL, creator TEXT NOT NULL,
                    numerical_annotations INTEGER NOT NULL CHECK (numerical_annotations >= 0),
                    flight_fit_eligible INTEGER NOT NULL CHECK (flight_fit_eligible IN (0, 1)),
                    record_json TEXT NOT NULL, record_sha256 TEXT NOT NULL
                )""")
                for record in records:
                    encoded = json.dumps(record, sort_keys=True, ensure_ascii=False,
                                         separators=(",", ":"), allow_nan=False)
                    connection.execute("INSERT INTO sources VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                                       (record["source_id"], record["game"], record["admission"],
                                        record["inspection_date"], record["url"], record["creator"],
                                        record["numerical_annotations"], int(record["flight_fit_eligible"]),
                                        encoded, hashlib.sha256(encoded.encode("utf-8")).hexdigest()))
                connection.executemany("INSERT INTO metadata VALUES (?, ?)",
                                       [(key, json.dumps(value)) for key, value in metadata.items()])
            if connection.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
                raise ValueError("SQLite integrity check failed.")
        with (bundle / "overview.svg").open("w", encoding="utf-8", newline="\n") as figure:
            figure.write(overview.render(records))
        metadata["artifact_sha256"] = {name: digest(bundle / name) for name in ("sources.sqlite", "overview.svg")}
        (bundle / "manifest.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
        # Publish only a completed database and matching figure into a new directory.
        shutil.copytree(bundle, destination)
    return metadata


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New directory for the database, overview and manifest.")
    parser.add_argument("--sources", type=Path, default=ROOT / "data" / "sources")
    parser.add_argument("--revision", default="unknown", help="Repository revision for the supplied records, if known.")
    args = parser.parse_args()
    try:
        result = build_catalog(args.sources, args.output, args.revision)
    except (OSError, ValueError, TypeError, KeyError, OverflowError, sqlite3.Error) as error:
        print("Source catalog failed: " + str(error), file=sys.stderr)
        return 1
    print(f"Stored {result['source_count']} source records; {result['accepted_coordinate_rows']} declared coordinate rows.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
