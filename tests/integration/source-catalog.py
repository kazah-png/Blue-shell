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
