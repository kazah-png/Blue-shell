# SQLite source-register snapshots

Use Python 3.9 or later, with its standard-library SQLite support, to build a new snapshot of `data/sources/*.json`:

```text
python scripts/source-catalog.py work/source-catalog
```

Choose a directory that does not exist. The command creates `sources.sqlite`, `overview.svg` and `manifest.json`; it does not modify the source JSON or update an existing database. Use `--revision COMMIT` to declare the corresponding repository revision, otherwise it is explicitly `unknown`. Blank revision declarations are rejected. Actions supplies its actual revision and publishes this bundle as `video-source-catalog`. `--sources DIRECTORY` selects another directory of records following the same basic schema.

The four current records are previously inspected MK64 and Double Dash sources, all declared qualitative-only with zero accepted coordinate rows. Exporting them is not a new inspection, and the original inspection dates remain unchanged. The SQLite catalog is a source-register snapshot, not an experiment store, annotation importer, calibration result or independent admission assessment. The JSON files remain the maintained records; changes require a fresh export.

```mermaid
flowchart LR
  A[Source JSON records] --> B[Validate identifiers and summary fields]
  B --> C[SQLite summary columns and complete JSON]
  B --> D[Matching declared-status SVG]
  C --> E[New bundle with reproduction manifest]
  D --> E
```

The figure describes the export process, not a physical experiment. The exported `overview.svg` is generated from the same in-memory records inserted into SQLite, rather than a second read of potentially changed files.

## Schema and provenance

Version 1 uses exactly two ordinary rowid tables, `metadata` and
`sources`, with a text primary key (and its SQLite-created index)
in each table. The defining SQL, declared types, NOT NULL and CHECK
constraints form part of the exporter schema. `PRAGMA user_version`
is `1`. The `sources` table has one row per unique `source_id`:

| Column | Meaning |
| --- | --- |
| `source_id` | Nonblank source identifier, primary key |
| `game`, `admission`, `inspection_date`, `url`, `creator` | Declared source summary, retained as text |
| `numerical_annotations` | Nonnegative count of accepted decoded-frame coordinate rows, not HUD readings |
| `flight_fit_eligible` | Declared boolean, stored as SQLite `0` or `1` |
| `record_json` | Complete record, including notes, sampled observations, nested fields and explicit nulls |
| `record_sha256` | SHA-256 of the UTF-8 bytes of the stored canonical JSON text |

Canonical JSON uses sorted keys, compact separators and unescaped Unicode. Its digest identifies that stored representation, **not** the original JSON file's formatting or a video recording. Parameterized inserts preserve quotes and text as data. Counts must fit SQLite's signed 64-bit integer storage. The shared overview loader checks required text fields, unique identifiers, annotation counts and booleans; it does not validate all nested fields, date/URL semantics, or the truth of source claims. The overview loader and the catalog verifier share a strict JSON decoder. Duplicate members at any nesting depth (including escaped spellings of the same key), non-finite numeric literals and numeric exponents that overflow to infinity are rejected before rendering or export. Finite numbers retain standard Python JSON numeric semantics; this is not arbitrary-precision decimal storage.

The `metadata` table holds `key` and JSON-encoded `value_json`: schema version, declared repository revision, Python/SQLite versions, generator-script checksums, source count, total declared coordinate rows and scope. The external manifest repeats these values and adds SHA-256 checksums of the finalized database and SVG. These checksums identify artifacts, not authenticity. A revision supplied manually is a declaration; the script does not check it against Git or prove the input directory matches that revision. Reproducibility means equivalent stored records and figures; byte-identical SQLite files across SQLite versions are not promised.

## Verify an exported bundle

```text
python scripts/source-catalog.py work/source-catalog --verify
```

This checks the database and SVG against the manifest, verifies SQLite
integrity, and reconciles the stored metadata, counts and record checksums.
Before querying application tables, the verifier compares the
[SQLite schema table](https://sqlite.org/schematab.html) with the exporter's
two version-1 table definitions (ignoring whitespace) and their two
implicit primary-key indexes. Extra objects, substituted views,
WITHOUT ROWID tables, shadowed rowid columns, changed types,
collations or missing constraints fail verification even if every
retained value and artifact digest agrees. The original source
export format has not changed; this checks its structure, not
byte-identical database pages or SQLite's internal page numbering.
Both the manifest and SQLite metadata must independently satisfy the exact
version-1 field inventory: integer schema version 1, nonblank revision and
tool-version strings, lowercase 64-digit SHA-256 digests, the fixed scope
declaration, a positive source count and a nonnegative coordinate-row count
within SQLite's signed 64-bit range. Booleans and floating-point values are
not counts, even when numerically equal to integers. Duplicate JSON members
(including artifact names) and duplicate SQLite metadata keys are rejected.
Generator digests are retained declarations, not checked against the
currently installed scripts.
Each retained JSON record must also satisfy the exporter's required-field
checks and match its canonical serialized representation. All eight
queryable summary columns must agree with the corresponding JSON fields,
including the exact source identifier, annotation count and boolean
declaration. Stored text must be text, and numeric summaries and aggregate
counts must be integers rather than merely numerically equal values.
The verifier also renders the complete validated database
records in their original export order (ascending rowid in the
version-1 table) and compares the resulting UTF-8 bytes with the
exported overview. This does not need the original source directory
and does not rewrite the SVG. Use a verifier with a matching overview
renderer revision for bundles created before future format changes;
the manifest records that generator's digest.
Recomputed artifact and record digests alone cannot make an
inconsistent snapshot pass.
It returns a nonzero exit status for an incomplete or inconsistent bundle
and never regenerates files. Use it after copying or downloading a snapshot.
The check establishes internal consistency, not source authenticity or the
accuracy of the recorded declarations.

## Read-only query

From the repository root, this command reads the default example output without creating or changing a database:

```text
python -c "import sqlite3; c=sqlite3.connect('file:work/source-catalog/sources.sqlite?mode=ro', uri=True); print(c.execute('SELECT source_id, admission, numerical_annotations FROM sources ORDER BY source_id').fetchall()); c.close()"
```

Use `SELECT record_json FROM sources WHERE source_id = ?` with a bound parameter when retrieving the complete evidence notes. Keep the SVG and manifest beside the database. Queries count stored declarations; neither record count nor annotation count establishes the number of independent experimental trials.

## Validation and failure behavior

`python tests/integration/source-catalog.py` tests full JSON round trips, stored digests, the matching graph, query totals, metadata and refusal to overwrite an existing bundle. The verification tests also cover eight mismatched summary columns and
invalid, noncanonical or malformed JSON with recomputed digests.
Eight substituted SVGs with matching artifact digests cover incorrect
labels, totals, status, order, missing/extra records and unrelated
content. Seventeen metadata corruptions previously accepted despite
matching artifact digests cover missing/extra fields, equal-looking numeric
types, malformed declarations, duplicate keys and inconsistent SQLite
value types. Blank export revisions are rejected before publication. Ten ambiguous or non-finite input records are rejected by the common loader, without changing their source text or creating a bundle; a valid nested Unicode record still round-trips.
Fifteen schema substitutions use freshly computed artifact digests
and unchanged canonical source records and metadata; fourteen had
passed verification before structural checking was introduced. The
tests also retain a valid version-1 database rebuilt with equivalent
SQL whitespace to check that formatting differences do not prevent
verification.
A valid snapshot with source IDs ordered differently from
filenames, escaped Unicode text and unavailable original records still
verifies. Checks leave the input bundle unchanged. Invalid or duplicate records fail before
the destination is created. The database is built transactionally in a temporary directory, closed and checked with SQLite's integrity check before publication. A filesystem failure during the final directory copy can leave a partial output; the command then fails, and that directory must not be treated as a completed catalog. Preserve an existing bundle and use a new destination when retrying.
