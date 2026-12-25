#!/usr/bin/env python3
"""Build or verify a SQLite snapshot of declared video-source records."""

import argparse
from contextlib import closing
import hashlib
import importlib.util
import json
import re
from pathlib import Path
import shutil
import sqlite3
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("source_overview", Path(__file__).with_name("source-overview.py"))
overview = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(overview)


ARTIFACTS = ("sources.sqlite", "overview.svg")
SCOPE = "Declared source records; no new inspection, measurements, calibration or experiment store."
METADATA_FIELDS = {
    "schema_version", "repository_revision", "python_version", "sqlite_version",
    "generator_sha256", "overview_generator_sha256", "source_count",
    "accepted_coordinate_rows", "scope",
}

# Version 1 is an exported artifact with two ordinary rowid tables. Share
# the defining statements with verification, keeping the original layout.
SCHEMA_SQL = {
    "metadata": "CREATE TABLE metadata (key TEXT PRIMARY KEY NOT NULL, value_json TEXT NOT NULL)",
    "sources": """CREATE TABLE sources (
        source_id TEXT PRIMARY KEY NOT NULL,
        game TEXT NOT NULL, admission TEXT NOT NULL, inspection_date TEXT NOT NULL,
        url TEXT NOT NULL, creator TEXT NOT NULL,
        numerical_annotations INTEGER NOT NULL CHECK (numerical_annotations >= 0),
        flight_fit_eligible INTEGER NOT NULL CHECK (flight_fit_eligible IN (0, 1)),
        record_json TEXT NOT NULL, record_sha256 TEXT NOT NULL
    )""",
}


def unique_json_members(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"Duplicate JSON member: {key}.")
        result[key] = value
    return result


def reject_nonfinite(value):
    raise ValueError(f"Non-finite JSON number: {value}.")


def strict_json(text):
    return json.loads(text, object_pairs_hook=unique_json_members,
                      parse_constant=reject_nonfinite)


def valid_checksum(value):
    return isinstance(value, str) and re.fullmatch(r"[0-9a-f]{64}", value) is not None


def validate_metadata(metadata):
    if not isinstance(metadata, dict) or set(metadata) != METADATA_FIELDS:
        raise ValueError("Catalog metadata must contain exactly the version-1 fields.")
    if type(metadata["schema_version"]) is not int or metadata["schema_version"] != 1:
        raise ValueError("Unsupported catalog metadata schema version.")
    for key in ("repository_revision", "python_version", "sqlite_version"):
        if not isinstance(metadata[key], str) or not metadata[key].strip():
            raise ValueError(f"Invalid catalog metadata text: {key}.")
    for key in ("generator_sha256", "overview_generator_sha256"):
        if not valid_checksum(metadata[key]):
            raise ValueError(f"Invalid catalog metadata checksum: {key}.")
    for key, minimum in (("source_count", 1), ("accepted_coordinate_rows", 0)):
        if type(metadata[key]) is not int or not minimum <= metadata[key] < 2**63:
            raise ValueError(f"Invalid catalog metadata count: {key}.")
    if metadata["scope"] != SCOPE:
        raise ValueError("Unsupported catalog scope declaration.")


def normalized_schema_sql(sql):
    # SQLite preserves the CREATE definition with documented normalization.
    # Our v1 definitions contain no quoted text or string literals; only
    # permit differences in whitespace, not in constraints or identifiers.
    return " ".join(sql.split()) if sql is not None else None


def validate_schema(connection):
    # sqlite_master is the historical alias of sqlite_schema, available in
    # older SQLite versions as well. Each text primary key creates one
    # autoindex with NULL SQL; WITHOUT ROWID, views and user-added objects
    # do not have this inventory. Check before querying application tables.
    expected = []
    for table, sql in SCHEMA_SQL.items():
        expected.append(("table", table, table, normalized_schema_sql(sql)))
        expected.append(("index", f"sqlite_autoindex_{table}_1", table, None))
    actual = [(kind, name, table, normalized_schema_sql(sql))
              for kind, name, table, sql in connection.execute(
                  "SELECT type, name, tbl_name, sql FROM main.sqlite_master ORDER BY type, name, tbl_name")]
    if actual != sorted(expected, key=lambda row: row[:3]):
        raise ValueError("Unexpected SQLite catalog schema: expected the version-1 tables and primary-key indexes.")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def canonical_record(record):
    return json.dumps(record, sort_keys=True, ensure_ascii=False,
                      separators=(",", ":"), allow_nan=False)


def record_summary(record):
    return (*[record[field] for field in overview.TEXT_FIELDS],
            record["numerical_annotations"], int(record["flight_fit_eligible"]))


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
            "scope": SCOPE,
        }
        validate_metadata(metadata)
        with closing(sqlite3.connect(database)) as connection:
            with connection:
                connection.execute("PRAGMA user_version = 1")
                for sql in SCHEMA_SQL.values():
                    connection.execute(sql)
                for record in records:
                    encoded = canonical_record(record)
                    connection.execute("INSERT INTO sources VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                                       (*record_summary(record), encoded,
                                        hashlib.sha256(encoded.encode("utf-8")).hexdigest()))
                connection.executemany("INSERT INTO metadata VALUES (?, ?)",
                                       [(key, json.dumps(value)) for key, value in metadata.items()])
            validate_schema(connection)
            if connection.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
                raise ValueError("SQLite integrity check failed.")
        with (bundle / "overview.svg").open("w", encoding="utf-8", newline="\n") as figure:
            figure.write(overview.render(records))
        metadata["artifact_sha256"] = {name: digest(bundle / name) for name in ARTIFACTS}
        (bundle / "manifest.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
        # Publish only a completed database and matching figure into a new directory.
        shutil.copytree(bundle, destination)
    return metadata


def verify_catalog(directory):
    """Check that the files and summary agree, without rewriting the bundle."""
    manifest = strict_json((directory / "manifest.json").read_text(encoding="utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("Expected a source catalog manifest object.")
    checksums = manifest.get("artifact_sha256")
    if (not isinstance(checksums, dict) or set(checksums) != set(ARTIFACTS)
            or not all(valid_checksum(value) for value in checksums.values())):
        raise ValueError("Manifest must name exactly the SQLite database and SVG artifacts with SHA-256 digests.")
    declared = {key: value for key, value in manifest.items() if key != "artifact_sha256"}
    validate_metadata(declared)
    figure = (directory / "overview.svg").read_bytes()
    if hashlib.sha256(figure).hexdigest() != checksums["overview.svg"]:
        raise ValueError("Artifact checksum mismatch: overview.svg.")
    if digest(directory / "sources.sqlite") != checksums["sources.sqlite"]:
        raise ValueError("Artifact checksum mismatch: sources.sqlite.")
    database = (directory / "sources.sqlite").resolve()
    for suffix in ("-wal", "-shm", "-journal"):
        if database.with_name(database.name + suffix).exists():
            raise ValueError("SQLite snapshot must not include a live journal or WAL sidecar.")
    with closing(sqlite3.connect(database.as_uri() + "?mode=ro&immutable=1", uri=True)) as connection:
        connection.execute("PRAGMA trusted_schema = OFF")
        if connection.execute("PRAGMA user_version").fetchone() != (1,):
            raise ValueError("Unsupported SQLite catalog schema version.")
        validate_schema(connection)
        if connection.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
            raise ValueError("SQLite integrity check failed.")
        metadata = {}
        for key, value in connection.execute("SELECT key, value_json FROM metadata"):
            if not isinstance(key, str) or key in metadata:
                raise ValueError("Invalid or duplicate SQLite metadata key.")
            if not isinstance(value, str):
                raise ValueError(f"Invalid SQLite metadata JSON: {key}.")
            metadata[key] = strict_json(value)
        validate_metadata(metadata)
        if metadata != declared:
            raise ValueError("Manifest and SQLite metadata disagree.")
        counts = connection.execute(
            "SELECT count(*), coalesce(sum(numerical_annotations), 0) FROM sources"
        ).fetchone()
        if (any(type(value) is not int for value in counts)
                or counts != (manifest["source_count"], manifest["accepted_coordinate_rows"])):
            raise ValueError("Stored source counts do not match the catalog summary.")
        # The exporter inserts records in source filename order. Rowid
        # records that order in the version-1 table, even when source_id
        # sorts differently. Do not fetch the original JSON files again.
        records = []
        for *summary, encoded, checksum in connection.execute(
            "SELECT source_id, game, admission, inspection_date, url, creator, "
            "numerical_annotations, flight_fit_eligible, record_json, record_sha256 "
            "FROM sources ORDER BY rowid"
        ):
            source_id = summary[0]
            if not isinstance(encoded, str) or hashlib.sha256(encoded.encode("utf-8")).hexdigest() != checksum:
                raise ValueError(f"Stored record checksum mismatch: {source_id}.")
            record = strict_json(encoded)
            overview.validate_record(record, source_id)
            if canonical_record(record) != encoded:
                raise ValueError(f"Stored record is not canonical JSON: {source_id}.")
            if (not all(isinstance(value, str) for value in summary[:6])
                    or any(type(value) is not int for value in summary[6:])
                    or tuple(summary) != record_summary(record)):
                raise ValueError(f"Stored record summary mismatch: {source_id}.")
            records.append(record)
        if overview.render(records).encode("utf-8") != figure:
            raise ValueError("Stored overview does not match the catalog records.")
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="Directory for the database, overview and manifest.")
    parser.add_argument("--verify", action="store_true", help="Check an existing bundle without changing it.")
    parser.add_argument("--sources", type=Path, default=ROOT / "data" / "sources")
    parser.add_argument("--revision", default="unknown", help="Repository revision for the supplied records, if known.")
    args = parser.parse_args()
    try:
        result = (verify_catalog(args.output) if args.verify
                  else build_catalog(args.sources, args.output, args.revision))
    except (OSError, ValueError, TypeError, KeyError, OverflowError, RecursionError, sqlite3.Error) as error:
        print("Source catalog failed: " + str(error), file=sys.stderr)
        return 1
    action = "Verified" if args.verify else "Stored"
    print(f"{action} {result['source_count']} source records; {result['accepted_coordinate_rows']} declared coordinate rows.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
