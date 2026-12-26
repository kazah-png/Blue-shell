"""Check SQLite source snapshots, full note preservation and non-destructive failures."""

from contextlib import closing
import hashlib
import importlib.util
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "scripts" / "source-catalog.py"
SPEC = importlib.util.spec_from_file_location("source_catalog", SCRIPT)
catalog = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(catalog)


class SourceCatalogTests(unittest.TestCase):
    def test_roundtrip_graph_and_manifest(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "catalog"
            sources = ROOT / "data" / "sources"
            records = catalog.overview.load_sources(sources)
            report = catalog.build_catalog(sources, output, "test-revision")
            with closing(catalog.sqlite3.connect((output / "sources.sqlite").as_uri() + "?mode=ro", uri=True)) as db:
                self.assertEqual(db.execute("PRAGMA user_version").fetchone(), (1,))
                self.assertEqual(db.execute("PRAGMA integrity_check").fetchone(), ("ok",))
                rows = db.execute("SELECT source_id, record_json, record_sha256 FROM sources ORDER BY source_id").fetchall()
                self.assertEqual([json.loads(row[1]) for row in rows], sorted(records, key=lambda row: row["source_id"]))
                for _, encoded, checksum in rows:
                    self.assertEqual(hashlib.sha256(encoded.encode("utf-8")).hexdigest(), checksum)
                self.assertEqual(db.execute("SELECT count(*), sum(numerical_annotations) FROM sources").fetchone(),
                                 (len(records), sum(row["numerical_annotations"] for row in records)))
                self.assertEqual(json.loads(db.execute("SELECT value_json FROM metadata WHERE key='repository_revision'").fetchone()[0]), "test-revision")
            self.assertEqual((output / "overview.svg").read_text(encoding="utf-8"), catalog.overview.render(records))
            self.assertEqual(json.loads((output / "manifest.json").read_text(encoding="utf-8")), report)
            for name, checksum in report["artifact_sha256"].items():
                self.assertEqual(catalog.digest(output / name), checksum)
            before = {path.name: path.read_bytes() for path in output.iterdir()}
            repeated = subprocess.run([sys.executable, str(SCRIPT), str(output)], capture_output=True, text=True)
            self.assertNotEqual(repeated.returncode, 0)
            self.assertEqual(repeated.stdout, "")
            self.assertEqual({path.name: path.read_bytes() for path in output.iterdir()}, before)

    def test_verify_detects_an_incomplete_or_mixed_bundle_without_rewriting(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "catalog with spaces"
            report = catalog.build_catalog(ROOT / "data" / "sources", output, "test-revision")
            command = [sys.executable, str(SCRIPT), str(output), "--verify"]
            before = {path.name: path.read_bytes() for path in output.iterdir()}
            verified = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(verified.returncode, 0, verified.stderr)
            self.assertIn(f"Verified {report['source_count']} source records", verified.stdout)
            self.assertEqual({path.name: path.read_bytes() for path in output.iterdir()}, before)

            with (output / "overview.svg").open("ab") as figure:
                figure.write(b"\n")
            failed = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("Artifact checksum mismatch: overview.svg", failed.stderr)
            (output / "overview.svg").write_bytes(before["overview.svg"])

            report["repository_revision"] = "different-revision"
            (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
            failed = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn("Manifest and SQLite metadata disagree", failed.stderr)
            (output / "manifest.json").write_bytes(before["manifest.json"])

            (output / "sources.sqlite").unlink()
            missing = subprocess.run(command, capture_output=True, text=True)
            self.assertNotEqual(missing.returncode, 0)
            self.assertFalse((output / "sources.sqlite").exists())

    def test_reconciles_every_summary_column_with_the_stored_record(self):
        # A re-created bundle can have fresh artifact hashes and still
        # disagree with its own complete records. No source claim is changed.
        fields = {"source_id": "different-id", "game": "different game",
                  "admission": "different status", "inspection_date": "different date",
                  "url": "different URL", "creator": "different creator",
                  "numerical_annotations": 1, "flight_fit_eligible": 1}
        record = {"source_id": "fixture", "game": "synthetic game",
                  "admission": "qualitative_only", "inspection_date": "2026-01-01",
                  "url": "https://example.invalid/video", "creator": "fixture",
                  "numerical_annotations": 0, "flight_fit_eligible": False}
        with tempfile.TemporaryDirectory() as temporary:
            sources = Path(temporary) / "records"
            sources.mkdir()
            (sources / "record.json").write_text(json.dumps(record), encoding="utf-8")
            for field, value in fields.items():
                with self.subTest(field=field):
                    output = Path(temporary) / field
                    report = catalog.build_catalog(sources, output)
                    with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                        db.execute(f"UPDATE sources SET {field} = ?", (value,))
                        if field == "numerical_annotations":
                            # Keep aggregates and external metadata consistent;
                            # the per-record comparison must still reject it.
                            report["accepted_coordinate_rows"] = value
                            db.execute("UPDATE metadata SET value_json = ? WHERE key = 'accepted_coordinate_rows'",
                                       (json.dumps(value),))
                    report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
                    (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    before = {path.name: path.read_bytes() for path in output.iterdir()}
                    failed = subprocess.run([sys.executable, str(SCRIPT), str(output), "--verify"],
                                            capture_output=True, text=True)
                    self.assertNotEqual(failed.returncode, 0)
                    self.assertIn("Stored record summary mismatch", failed.stderr)
                    self.assertEqual({path.name: path.read_bytes() for path in output.iterdir()}, before)

    def test_rejects_invalid_or_noncanonical_record_even_with_matching_digests(self):
        original = {"source_id": "fixture", "game": "synthetic game",
                    "admission": "qualitative_only", "inspection_date": "2026-01-01",
                    "url": "https://example.invalid/video", "creator": "fixture",
                    "numerical_annotations": 0, "flight_fit_eligible": False}
        def encode(record):
            return json.dumps(record, sort_keys=True, ensure_ascii=False, separators=(",", ":"))
        cases = {
            "invalid-json": "{",
            "not-object": "[]",
            "missing-field": encode({k: v for k, v in original.items() if k != "creator"}),
            "invalid-count-type": encode(dict(original, numerical_annotations=False)),
            "invalid-flag-type": encode(dict(original, flight_fit_eligible=0)),
            "nonfinite": encode(dict(original, note=float("nan"))),
            "duplicate-field": '{"source_id":"duplicate",' + encode(original)[1:],
            "noncanonical": json.dumps(original, indent=2),
        }
        with tempfile.TemporaryDirectory() as temporary:
            sources = Path(temporary) / "records"
            sources.mkdir()
            (sources / "record.json").write_text(json.dumps(original), encoding="utf-8")
            for label, encoded in cases.items():
                with self.subTest(label=label):
                    output = Path(temporary) / label
                    report = catalog.build_catalog(sources, output)
                    with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                        db.execute("UPDATE sources SET record_json = ?, record_sha256 = ?",
                                   (encoded, hashlib.sha256(encoded.encode("utf-8")).hexdigest()))
                    report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
                    (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    failed = subprocess.run([sys.executable, str(SCRIPT), str(output), "--verify"],
                                            capture_output=True, text=True)
                    self.assertNotEqual(failed.returncode, 0)
                    self.assertIn("Source catalog failed:", failed.stderr)

    def test_reconciles_the_figure_with_export_order_and_records(self):
        # Filename order deliberately differs from source ID order. The
        # records and counts here are synthetic, not new source inspections.
        original = {"source_id": "z-first", "game": "Café & <kart>",
                    "admission": "qualitative_only", "inspection_date": "2026-01-01",
                    "url": "https://example.invalid/video", "creator": "fixture",
                    "numerical_annotations": 0, "flight_fit_eligible": False}
        second = dict(original, source_id="a-second", game="Another synthetic game",
                      numerical_annotations=3)
        records = [original, second]
        with tempfile.TemporaryDirectory() as temporary:
            sources = Path(temporary) / "records"
            sources.mkdir()
            for filename, record in zip(("a.json", "b.json"), records):
                (sources / filename).write_text(json.dumps(record), encoding="utf-8")
            output = Path(temporary) / "catalog"
            report = catalog.build_catalog(sources, output)
            svg = (output / "overview.svg").read_bytes()
            self.assertEqual(svg, catalog.overview.render(records).encode("utf-8"))
            self.assertIn("Café &amp; &lt;kart&gt;".encode("utf-8"), svg)
            self.assertLess(svg.index(b"z-first"), svg.index(b"a-second"))
            sources.rename(Path(temporary) / "unavailable-originals")
            command = [sys.executable, str(SCRIPT), str(output), "--verify"]
            verified = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(verified.returncode, 0, verified.stderr)

            # Each substitute has a fresh manifest hash and is valid XML.
            # None is the canonical projection of the retained database.
            alternatives = {
                "changed-label": svg.replace(b"z-first", b"unrelated-id"),
                "changed-count": svg.replace(b"3 accepted coordinate rows", b"4 accepted coordinate rows"),
                "changed-status": svg.replace(b"qualitative only", b"unrelated status"),
                "wrong-order": catalog.overview.render(list(reversed(records))).encode("utf-8"),
                "missing-row": catalog.overview.render(records[:1]).encode("utf-8"),
                "extra-row": catalog.overview.render(records + [dict(second, source_id="extra")]).encode("utf-8"),
                "unrelated-svg": b'<svg xmlns="http://www.w3.org/2000/svg"><title>Other figure</title></svg>',
                "extra-content": svg.replace(b"</g></svg>", b"<text>Unrecorded claim</text></g></svg>"),
            }
            for label, altered in alternatives.items():
                with self.subTest(case=label):
                    self.assertNotEqual(altered, svg)
                    (output / "overview.svg").write_bytes(altered)
                    report["artifact_sha256"]["overview.svg"] = catalog.digest(output / "overview.svg")
                    (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    before = {path.name: path.read_bytes() for path in output.iterdir()}
                    failed = subprocess.run(command, capture_output=True, text=True)
                    self.assertNotEqual(failed.returncode, 0)
                    self.assertIn("Stored overview does not match the catalog records", failed.stderr)
                    self.assertEqual({path.name: path.read_bytes() for path in output.iterdir()}, before)
            (output / "overview.svg").write_bytes(svg)
            report["artifact_sha256"]["overview.svg"] = hashlib.sha256(svg).hexdigest()
            (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
            self.assertEqual(catalog.verify_catalog(output), report)

    def test_rejects_malformed_metadata_even_when_manifest_and_db_agree(self):
        cases = [
            ("schema_version", True), ("schema_version", 1.0),
            ("source_count", 1.0), ("accepted_coordinate_rows", False),
            ("accepted_coordinate_rows", 0.0),
            ("repository_revision", None), ("python_version", []),
            ("sqlite_version", ""), ("generator_sha256", "not-a-digest"),
            ("overview_generator_sha256", "A"*64), ("scope", "unrecorded scope"),
        ]
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            for index, (key, value) in enumerate(cases):
                with self.subTest(key=key, value=value):
                    output = Path(temporary) / str(index)
                    report = catalog.build_catalog(sources, output)
                    report[key] = value
                    with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                        db.execute("UPDATE metadata SET value_json = ? WHERE key = ?",
                                   (json.dumps(value), key))
                    report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
                    (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    self.assert_failed_verification(output)

            for label, key in (("missing", "generator_sha256"), ("extra", "extra_metadata")):
                with self.subTest(label=label):
                    output = Path(temporary) / label
                    report = catalog.build_catalog(sources, output)
                    with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                        if label == "missing":
                            del report[key]
                            db.execute("DELETE FROM metadata WHERE key = ?", (key,))
                        else:
                            report[key] = "unexpected"
                            db.execute("INSERT INTO metadata VALUES (?, ?)", (key, json.dumps(report[key])))
                    report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
                    (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    self.assert_failed_verification(output)

    def test_rejects_duplicate_manifest_members_and_database_metadata_keys(self):
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            output = Path(temporary) / "catalog"
            report = catalog.build_catalog(sources, output)
            path = output / "manifest.json"
            original = path.read_text(encoding="utf-8")
            duplicates = [
                original.replace('"schema_version": 1', '"schema_version": 2, "schema_version": 1'),
                original.replace('"overview.svg":', '"overview.svg": "wrong", "overview.svg":'),
            ]
            for altered in duplicates:
                with self.subTest(manifest=altered[:80]):
                    self.assertNotEqual(altered, original)
                    path.write_text(altered, encoding="utf-8")
                    self.assert_failed_verification(output)
            path.write_text(original, encoding="utf-8")
            with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                db.execute("ALTER TABLE metadata RENAME TO old_metadata")
                db.execute("CREATE TABLE metadata (key TEXT, value_json TEXT)")
                db.execute("INSERT INTO metadata SELECT * FROM old_metadata")
                db.execute("INSERT INTO metadata SELECT * FROM old_metadata WHERE key = 'schema_version'")
                db.execute("DROP TABLE old_metadata")
            report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
            path.write_text(json.dumps(report), encoding="utf-8")
            self.assert_failed_verification(output)

    def test_rejects_type_mismatch_between_otherwise_equal_metadata(self):
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            output = Path(temporary) / "catalog"
            report = catalog.build_catalog(sources, output)
            # Python equality treats False and 0 as equal. Both interfaces
            # must independently validate their schema rather than rely on ==.
            with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                db.execute("UPDATE metadata SET value_json = 'false' WHERE key = 'accepted_coordinate_rows'")
            report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
            (output / "manifest.json").write_text(json.dumps(report), encoding="utf-8")
            self.assert_failed_verification(output)

    @staticmethod
    def metadata_fixture(directory):
        sources = directory / "records"
        sources.mkdir()
        record = {"source_id": "metadata-fixture", "game": "synthetic game",
                  "admission": "qualitative_only", "inspection_date": "2026-01-01",
                  "url": "https://example.invalid/video", "creator": "fixture",
                  "numerical_annotations": 0, "flight_fit_eligible": False}
        (sources / "record.json").write_text(json.dumps(record), encoding="utf-8")
        return sources

    def test_rejects_blank_revision_before_publication(self):
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            for index, revision in enumerate(("", "   ")):
                output = Path(temporary) / str(index)
                with self.assertRaisesRegex(ValueError, "repository_revision"):
                    catalog.build_catalog(sources, output, revision)
                self.assertFalse(output.exists())

    def assert_failed_verification(self, output, expected_error=None):
        before = {path.name: path.read_bytes() for path in output.iterdir()}
        failed = subprocess.run([sys.executable, str(SCRIPT), str(output), "--verify"],
                                capture_output=True, text=True)
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("Source catalog failed:", failed.stderr)
        if expected_error is not None:
            self.assertIn(expected_error, failed.stderr)
        self.assertEqual(failed.stdout, "")
        self.assertEqual({path.name: path.read_bytes() for path in output.iterdir()}, before)

    def test_rejects_schema_substitutions_even_with_consistent_artifact_digests(self):
        # The existing verifier already checks all row values. Keep those
        # values and original ordering while changing only the v1 schema.
        def rebuild(db, table, transform):
            sql = db.execute("SELECT sql FROM sqlite_master WHERE name=?", (table,)).fetchone()[0]
            changed = transform(sql)
            self.assertNotEqual(changed, sql)
            db.execute(f"ALTER TABLE {table} RENAME TO old_{table}")
            db.execute(changed)
            columns = ", ".join(row[1] for row in db.execute(f"PRAGMA table_info(old_{table})"))
            db.execute(f"INSERT INTO {table} ({columns}) SELECT {columns} FROM old_{table} ORDER BY rowid")
            db.execute(f"DROP TABLE old_{table}")

        def view(db, table):
            db.execute(f"ALTER TABLE {table} RENAME TO old_{table}")
            db.execute(f"CREATE VIEW {table} AS SELECT * FROM old_{table}")

        changes = {
            "extra-table": lambda db: db.execute("CREATE TABLE other (note TEXT)"),
            "extra-view": lambda db: db.execute("CREATE VIEW other AS SELECT source_id FROM sources"),
            "extra-index": lambda db: db.execute("CREATE INDEX other ON sources (game)"),
            "extra-trigger": lambda db: db.execute(
                "CREATE TRIGGER other AFTER INSERT ON sources BEGIN SELECT 1; END"),
            "metadata-without-primary-key": lambda db: rebuild(
                db, "metadata", lambda sql: sql.replace(" PRIMARY KEY", "")),
            "metadata-without-rowid": lambda db: rebuild(
                db, "metadata", lambda sql: sql+" WITHOUT ROWID"),
            "metadata-view": lambda db: view(db, "metadata"),
            "sources-view": lambda db: view(db, "sources"),
            "extra-source-column": lambda db: db.execute("ALTER TABLE sources ADD COLUMN notes TEXT"),
            "shadowed-rowid": lambda db: rebuild(
                db, "sources", lambda sql: sql.rstrip()[:-1]+", rowid INTEGER DEFAULT 1)"),
            "numeric-affinity": lambda db: rebuild(
                db, "sources", lambda sql: sql.replace("INTEGER NOT NULL", "REAL NOT NULL")),
            "no-annotation-check": lambda db: rebuild(
                db, "sources", lambda sql: sql.replace(" CHECK (numerical_annotations >= 0)", "")),
            "no-boolean-check": lambda db: rebuild(
                db, "sources", lambda sql: sql.replace(" CHECK (flight_fit_eligible IN (0, 1))", "")),
            "sources-without-primary-key": lambda db: rebuild(
                db, "sources", lambda sql: sql.replace(" PRIMARY KEY", "")),
            "source-key-collation": lambda db: rebuild(
                db, "sources", lambda sql: sql.replace("source_id TEXT", "source_id TEXT COLLATE NOCASE")),
        }
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            for label, change in changes.items():
                with self.subTest(case=label):
                    output = Path(temporary)/label
                    report = catalog.build_catalog(sources, output)
                    with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db, db:
                        before = db.execute("SELECT source_id, record_json, record_sha256 FROM sources").fetchall()
                        metadata = db.execute("SELECT key, value_json FROM metadata ORDER BY key").fetchall()
                        change(db)
                        self.assertEqual(db.execute("PRAGMA integrity_check").fetchall(), [("ok",)])
                        self.assertEqual(db.execute(
                            "SELECT source_id, record_json, record_sha256 FROM sources").fetchall(), before)
                        self.assertEqual(db.execute(
                            "SELECT key, value_json FROM metadata ORDER BY key").fetchall(), metadata)
                    report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output / "sources.sqlite")
                    (output/"manifest.json").write_text(json.dumps(report), encoding="utf-8")
                    self.assert_failed_verification(output, "Unexpected SQLite catalog schema")

    def test_whitespace_equivalent_version_one_schema_verifies(self):
        with tempfile.TemporaryDirectory() as temporary:
            sources = self.metadata_fixture(Path(temporary))
            output = Path(temporary)/"catalog"
            report = catalog.build_catalog(sources, output)
            with closing(catalog.sqlite3.connect(output/"sources.sqlite")) as db, db:
                for table in ("metadata", "sources"):
                    sql = db.execute("SELECT sql FROM sqlite_master WHERE name=?", (table,)).fetchone()[0]
                    db.execute(f"ALTER TABLE {table} RENAME TO old_{table}")
                    db.execute("\n".join(sql.split()))
                    db.execute(f"INSERT INTO {table} SELECT * FROM old_{table} ORDER BY rowid")
                    db.execute(f"DROP TABLE old_{table}")
            report["artifact_sha256"]["sources.sqlite"] = catalog.digest(output/"sources.sqlite")
            (output/"manifest.json").write_text(json.dumps(report), encoding="utf-8")
            self.assertEqual(catalog.verify_catalog(output), report)

    def test_source_json_rejects_ambiguous_or_nonfinite_members_before_export(self):
        record = {"source_id": "fixture", "game": "synthetic game",
                  "admission": "qualitative_only", "inspection_date": "2026-01-01",
                  "url": "https://example.invalid/video", "creator": "fixture",
                  "numerical_annotations": 0, "flight_fit_eligible": False}
        base = json.dumps(record, ensure_ascii=False)
        cases = {
            "duplicate-summary": '{"game":"other", ' + base[1:],
            "equal-duplicate": '{"source_id":"fixture", ' + base[1:],
            "escaped-duplicate": r'{"sourc\u0065_id":"other", ' + base[1:],
            "nested-duplicate": base[:-1] + ', "notes":{"text":"a","text":"b"}}',
            "array-duplicate": base[:-1] + ', "notes":[{"a":1,"a":2}]}',
            "nan": base[:-1] + ', "notes":[NaN]}',
            "positive-infinity": base[:-1] + ', "notes":[Infinity]}',
            "negative-infinity": base[:-1] + ', "notes":[-Infinity]}',
            "positive-overflow": base[:-1] + ', "notes":[1e10000]}',
            "negative-overflow": base[:-1] + ', "notes":[-1e10000]}',
        }
        with tempfile.TemporaryDirectory() as temporary:
            sources = Path(temporary) / "records"
            sources.mkdir()
            path = sources / "fixture.json"
            output = Path(temporary) / "catalog"
            for label, payload in cases.items():
                with self.subTest(case=label):
                    path.write_text(payload, encoding="utf-8")
                    with self.assertRaisesRegex(ValueError, "Duplicate JSON member|Non-finite JSON number"):
                        catalog.overview.load_sources(sources)
                    with self.assertRaisesRegex(ValueError, "Duplicate JSON member|Non-finite JSON number"):
                        catalog.build_catalog(sources, output)
                    self.assertFalse(output.exists())
                    self.assertEqual(path.read_text(encoding="utf-8"), payload)
            # Distinct keys in distinct objects, escaped Unicode and finite
            # scientific notation remain ordinary JSON data.
            valid = dict(record, notes=[{"text": "Café", "value": 1.25e-100},
                                        {"text": "other", "value": -1e100}])
            path.write_text(json.dumps(valid), encoding="utf-8")
            self.assertEqual(catalog.overview.load_sources(sources), [valid])
            report = catalog.build_catalog(sources, output)
            self.assertEqual(catalog.verify_catalog(output), report)
            with closing(catalog.sqlite3.connect(output / "sources.sqlite")) as db:
                self.assertEqual(json.loads(db.execute("SELECT record_json FROM sources").fetchone()[0]), valid)

    def test_invalid_records_never_publish(self):
        original = catalog.overview.load_sources(ROOT / "data" / "sources")[0]
        cases = [[], [None], [original, original],
                 [dict(original, numerical_annotations=-1)],
                 [dict(original, numerical_annotations=2 ** 63)],
                 [dict(original, flight_fit_eligible="false")],
                 [dict(original, source_id=" ")],
                 [original, dict(original, source_id="synthetic-invalid", note=float("nan"))]]
        with tempfile.TemporaryDirectory() as temporary:
            for index, records in enumerate(cases):
                with self.subTest(case=index):
                    folder = Path(temporary) / str(index)
                    folder.mkdir()
                    for number, record in enumerate(records):
                        (folder / f"{number}.json").write_text(json.dumps(record), encoding="utf-8")
                    output = Path(temporary) / f"output-{index}"
                    failed = subprocess.run([sys.executable, str(SCRIPT), str(output), "--sources", str(folder)],
                                            capture_output=True, text=True)
                    self.assertNotEqual(failed.returncode, 0)
                    self.assertEqual(failed.stdout, "")
                    self.assertIn("Source catalog failed:", failed.stderr)
                    self.assertFalse(output.exists())


if __name__ == "__main__":
    unittest.main()
