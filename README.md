# BLUE-SHELL

<p align="center">
  <img src="assets/blue-shell-icon.svg" alt="Blue Shell computational research icon" width="160" height="160">
</p>

BLUE-SHELL is a Haskell computational research platform for explicit, reproducible models of the Spiny Shell across the Mario Kart series.

The initial implementation provides a typed game registry, provenance-aware parameters, a pure fourth-order Runge–Kutta trajectory integrator with per-game acceleration, a thermodynamic energy budget, uncertainty intervals, conjecture evaluation, experiment records, and a command-line executable.

## Visual demonstrations

These are generated outputs you can reproduce. The trajectory uses the nominal model; the annotation and timing examples use explicitly synthetic inputs. None is a measurement of gameplay.

### Model trajectory

<p align="center">
  <img src="data/export/mk64_nominal.svg" alt="Nominal MK64 model: 51 samples over five seconds, x from 0 to 87.5 metres and y zero" width="560">
</p>

Five seconds of the nominal MK64 model, starting from rest. Gold marks the start and pink the end. This is a spatial x/y plot: the line is horizontal because this reduced model has no vertical motion. Axes scale independently in metres, so geometric angles are not preserved.

<details>
<summary>Data and reproduction</summary>

[51-sample CSV](data/export/mk64_nominal.csv) · [Capture of tool versions and revision](data/export/mk64_nominal-manifest.txt) · [Generating Actions run](https://github.com/kazah-png/Blue-shell/actions/runs/50573434512)

```text
cabal run -v0 blue-shell -- plot > trajectory.svg
cabal run -v0 blue-shell -- export > trajectory.csv
```

</details>

### Frame annotations and uncertainty

<p align="center">
  <img src="data/examples/synthetic-annotations.svg" alt="Eight synthetic frame annotations: gold centres and blue pixel-uncertainty rings, with no interpolation between samples" width="560">
</p>

Eight invented positions demonstrate the annotation format. Gold dots are annotated centres; blue rings are the supplied coordinate uncertainty in pixels. The image origin is top-left, and missing frames are not connected or interpolated. The example's curved arrangement is illustrative, not a fitted shell trajectory.

<details>
<summary>Data and reproduction</summary>

[Annotation CSV](data/examples/synthetic-annotations.csv) · [Segment declaration](data/examples/synthetic-segment.csv) · [Generation manifest](data/examples/synthetic-annotations-manifest.txt)

```text
cabal run -v0 blue-shell -- plot-frames data/examples/synthetic-annotations.csv data/examples/synthetic-segment.csv > annotations.svg
```

After building, `bash scripts/export-readme-demos.sh` recreates the image and its input bundle. Actions publishes it as `readme-annotation-demo`.

</details>

### Decoded video timing

<p align="center">
  <img src="data/examples/video-timing/timing.svg" alt="Synthetic five-fps video: nine decoded frame intervals of 200 milliseconds" width="560">
</p>

A generated two-second video contains ten frames at five frames per second. Its nine intervals are all 200 milliseconds. This checks source presentation timestamps; equal intervals do not establish unique game states or calibration to the game's clock.

<details>
<summary>Data and reproduction</summary>

[Timestamp CSV](data/examples/video-timing/frames.csv) · [Capture manifest](data/examples/video-timing/manifest.json) · [Reproduction commands](data/examples/video-timing/fixture-command.txt) · [Generating Actions run](https://github.com/kazah-png/Blue-shell/actions/runs/50575314937)

```text
ffmpeg -f lavfi -i testsrc2=size=160x90:rate=5:duration=2 -c:v ffv1 synthetic.mkv
python scripts/probe-video.py synthetic.mkv work/timing-demo --source-id synthetic-timing-fixture --synthetic
```

Choose a new output directory. The `synthetic-video-timing` Actions artifact also includes the generated source clip. See the [extraction protocol](docs/video_extraction.md) before applying this to gameplay.

</details>

For a visual frame-review demonstration, Actions also publishes `synthetic-video-frames`: three extracted PNGs, a local HTML gallery, a variable-interval timing plot, and manifests linking each image to its source frame and timestamp. Download and unpack that artifact, then open `gallery.html`. Reproduce it with `python tests/integration/video-frames.py work/frame-review-demo` (Python 3 and FFmpeg required; choose a fresh directory). This generated clip is not gameplay. See [selected-frame extraction](docs/video_extraction.md#extract-selected-images-for-visual-review) for the local-recording command and coordinate limitations.

For uncertain event timing, the [duration-window example and diagram](docs/event_timing.md) show how `eventDurationChecked` turns two justified windows into a duration range. Its synthetic example spans 0.375 to 0.75 source seconds; no game-time calibration is implied.

Reproduce that example as CSV with `cabal run -v0 blue-shell -- event-duration 1 1.125 1.5 1.75`. Actions publishes the CSV, diagram and reproduction manifest as `synthetic-event-duration`. The command retains the input bounds and rejects invalid windows before writing output.

## Quick start

```text
cabal build all
cabal test all
cabal run blue-shell -- simulate MK64 5 0.1
```

The current CLI accepts `simulate`, `validate`, `conjecture`, `export`, `plot`, `plot-frames`, `version`, and `help`. For example:

```text
cabal run blue-shell -- simulate MK64 5 0.1
cabal run -v0 blue-shell -- export > trajectory.csv
cabal run -v0 blue-shell -- plot > trajectory.svg
cabal run -v0 blue-shell -- plot-frames tests/fixtures/frame-observations.csv tests/fixtures/frame-segment.csv > annotations.svg
cabal run -v0 blue-shell -- plot-frames tests/fixtures/frame-observations.csv tests/fixtures/frame-segment.csv tests/fixtures/frame-timing.csv > checked-annotations.svg
```

Simulation arguments are positional: `GAME SECONDS STEP`. Game identifiers are `MK64`, `DoubleDash`, `DS`, `Wii`, `7`, `8`, and `World`. Use a nonnegative integer duration and a finite positive step. The CLI rejects invalid input, more than 1,000,000 integration steps, and non-finite results with stderr and a nonzero exit status, without partial stdout. Duration parsing uses unbounded integers so oversized values cannot wrap into small simulations. The five-second example above emits 51 samples (including the initial state) and a final distance of approximately 87.5 metres under constant acceleration of 7 m/s² from rest.

Simulation retains a fixed-step grid: it rounds the requested duration/step ratio to the nearest integer, with ties to even, rather than adding a shorter final step. The output now reports both `requested_time_s` and `simulated_time_s`; for `simulate MK64 1 0.3`, the actual endpoint is approximately 0.9 seconds. A very coarse step can yield no advance (`1 2` rounds to zero steps); choose a step appropriate to the desired time resolution. Zero duration returns the initial state. These CLI checks do not change the lower-level Haskell integrator or turn nominal trajectories into gameplay measurements.

<details>
<summary>Time-grid illustration: one second requested with 0.3-second steps</summary>

```mermaid
flowchart LR
  A["0 s: initial state"] --> B["0.3 s"] --> C["0.6 s"] --> D["0.9 s: final simulated sample"]
  D -. "No shorter final step is added" .-> E["1.0 s: requested endpoint only"]
```

This illustrates sample times, not a spatial trajectory. CI checks the four samples and the nominal MK64 distance of 2.835 metres at 0.9 seconds against the constant-acceleration formula.

</details>

The `-v0` option suppresses Cabal's normal output when redirecting CSV or SVG. `export` and `plot` describe the same five-second nominal MK64 simulation: 51 samples from rest at 0.1-second intervals, with a final x position of 87.5 metres. These two commands do not yet accept scenario arguments. After building, `bash scripts/export-nominal.sh` writes the matching CSV, SVG, and a revision/tool-version manifest to `work/nominal-experiment/`. Each successful Haskell Actions run provides this bundle as the `mk64-nominal-experiment` artifact after checking it against the constant-acceleration formula.

`plot-frames CSV MANIFEST` imports visible annotations and produces an SVG with coordinate-uncertainty rings in pixels. The one-record manifest independently declares experiment/source/segment identifiers, decoded capture dimensions, and the segment's origin in source presentation seconds. Every annotation must agree with it and pass geometry and timing validation. The example uses synthetic regression data, not game measurements; CI publishes these inputs and the generated SVG as `synthetic-frame-annotations`. The older `plot-frames CSV WIDTH HEIGHT ORIGIN_SECONDS` form remains available but derives identifiers from the first row. Errors go to stderr with a nonzero exit code. See the [extraction protocol](docs/video_extraction.md) for both CSV schemas and calibration limits.

The core model is deliberately dependency-light so it can be audited without a numerical runtime. The simulation uses SI units at its boundary and carries provenance on every game parameter.

Add the optional third input, `plot-frames CSV MANIFEST TIMING_CSV`, to check annotations against the complete `frames.csv` produced by the local-video indexer. Source IDs, decoded frame indices and presentation times must agree before the SVG is emitted. Annotation gaps and later segment origins are supported; a missing frame or incorrect source time is rejected. This checks table consistency, not source authenticity or game-clock calibration. CI includes a matching synthetic timing table with the `synthetic-frame-annotations` visual artifact.

For an available local recording, `python scripts/probe-video.py recording.mkv work/recording-timing --source-id YOUR-SOURCE-ID` writes a frame timestamp table, interval SVG, and capture manifest using FFmpeg's `ffprobe`. It does not locate the shell or calibrate playback to game time. See the [video protocol](docs/video_extraction.md#index-an-available-local-recording); CI publishes a decoded synthetic demonstration as `synthetic-video-timing`.

Before annotating a saved extraction, run `python scripts/verify-video-bundle.py recording.mkv work/recording-frames --source-id YOUR-SOURCE-ID --with-images` (Python 3.9+). It checks that the source, timing CSV/SVG and selected PNGs agree with their manifests and timestamp mappings. Omit `--with-images` for a timing-only bundle. Current synthetic Actions artifacts include the JSON verification report beside their graphics; see [verification scope and older bundles](docs/video_extraction.md#verify-a-saved-bundle-before-annotation).

## Model status

The MK64 and Double Dash parameter sets are reduced fitted models. They are useful for deterministic experiments, not claims about proprietary engine constants. Other games are represented in the registry and marked as planned or qualitative. No video-extracted dataset is bundled yet.

Public-footage research now includes an [inspected MK64 contact candidate with a visual event diagram](docs/video_extraction.md#mk64-clock-visible-contact-candidate-mk64-video-02) and a [source record with exploratory HUD readings](data/sources/mk64-video-02.json). The recording shows why running race time, temporary lap results and external timers must be kept separate. These inspection notes are not calibrated measurements and have not changed the nominal model parameters.

The [Double Dash booklet reference and provenance diagram](docs/video_extraction.md#double-dash-documentary-reference-mkdd-manual-01) document a separate source of qualitative claims and the checks needed before relating display mode, capture timing and the game clock.

<p align="center">
  <img src="assets/video-evidence.svg" alt="Video evidence register showing declared admission, accepted coordinate rows and flight-fit eligibility for each stored source" width="720">
</p>

This status figure summarizes the [stored MK64 and Double Dash video records](data/sources/), including the two previously inspected Double Dash tutorials. It excludes synthetic fixtures and exploratory HUD readings from accepted coordinate-row counts. Regenerate it with `python scripts/source-overview.py`; Actions checks that it matches the records. The [inspection protocol](docs/video_extraction.md#source-register) explains admission limits and provenance.

Export a queryable snapshot with `python scripts/source-catalog.py work/source-catalog` (choose a new directory). Actions publishes `video-source-catalog`: a SQLite database retaining the full source notes, the matching SVG overview, and a reproduction manifest. This persists declared evidence status, without adding measurements or changing admission. The shared source loader rejects duplicate JSON members and non-finite numbers before export. The read-only verifier also checks both version-1 table definitions, key indexes and stored types against the exporter. See the [catalog schema and read-only query example](docs/source_catalog.md).

The thermodynamic module is an assumption ledger: it computes kinetic energy, convective and radiative heat loss, entropy production, and an energy partition estimate. It is not a measurement of an in-game explosion.

## Known limitations

GitHub Actions runs the Haskell build and tests, Haddock documentation generation, a source-marker scan, and the Lean build. See the [current workflow results](https://github.com/kazah-png/Blue-shell/actions). Ormolu and HLint are not currently run by these workflows. External packages such as `dimensional`, `uncertain`, `sqlite-simple`, and `Chart` are intentionally not required by the first executable slice; their integration is recorded in `ROADMAP.md`.

The Lean project proves elementary natural-number properties of time, bounded addition, and a kinetic-energy expression. These proofs do not establish correctness of the Haskell integrator, floating-point calculations, or game mechanics. No extracted video observations are bundled.

## Research discipline

Every numeric input is classified as `EngineConstant`, `FittedParameter`, `ObservedValue`, `DerivedValue`, or `Conjecture`. A result is never promoted from a fitted model to an engine fact. See `docs/architecture.md` and `docs/thermodynamics.md`.

## Repository map

- `packages/blue-shell-core`: typed domain model and provenance registry.
- `packages/blue-shell-physics`: pure Runge–Kutta integration and game acceleration.
- `packages/blue-shell-thermo`: energy, heat-transfer, entropy, and exergy ledger.
- `packages/blue-shell-measure`: interval conversion and cross-game scaling.
- `packages/blue-shell-conjecture`: hypothesis status evaluation.
- `packages/blue-shell-data`: reproducibility records and CSV boundary.
- `packages/blue-shell-viz`: CSV and SVG trajectory output.
- `packages/blue-shell-cli`: the `blue-shell` executable.
- `prover/`: the Lean verification boundary.
- `data/`: schema fixtures and scenario inputs.

The SVG icon in `assets/blue-shell-icon.svg` is the scalable project visual for documentation. The generated PNG companion at `assets/blue-shell-icon.png` is retained for raster contexts; neither is evidence about the game engine.

Every experiment should produce a graphical artifact alongside its tabular output. The demonstrations above are saved snapshots; successful Actions runs publish fresh CSV/SVG bundles with their provenance.

## License

MIT. See [LICENSE](LICENSE).

