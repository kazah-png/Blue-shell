# BLUE-SHELL

<p align="center">
  <img src="assets/blue-shell-icon.svg" alt="Blue Shell computational research icon" width="160" height="160">
</p>

BLUE-SHELL is a Haskell computational research platform for explicit, reproducible models of the Spiny Shell across the Mario Kart series.

The initial implementation provides a typed game registry, provenance-aware parameters, a pure fourth-order Runge–Kutta trajectory integrator with per-game acceleration, a thermodynamic energy budget, uncertainty intervals, conjecture evaluation, experiment records, and a command-line executable.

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
```

Simulation arguments are positional: `GAME SECONDS STEP`. Game identifiers are `MK64`, `DoubleDash`, `DS`, `Wii`, `7`, `8`, and `World`. Use a nonnegative integer duration and a finite positive step; input validation is currently limited. The five-second example above emits 51 samples (including the initial state) and a final distance of approximately 87.5 metres under constant acceleration of 7 m/s² from rest.

The `-v0` option suppresses Cabal's normal output when redirecting CSV or SVG. `export` and `plot` describe the same five-second nominal MK64 simulation: 51 samples from rest at 0.1-second intervals, with a final x position of 87.5 metres. These two commands do not yet accept scenario arguments. After building, `bash scripts/export-nominal.sh` writes the matching CSV, SVG, and a revision/tool-version manifest to `work/nominal-experiment/`. Each successful Haskell Actions run provides this bundle as the `mk64-nominal-experiment` artifact after checking it against the constant-acceleration formula.

`plot-frames CSV MANIFEST` imports visible annotations and produces an SVG with coordinate-uncertainty rings in pixels. The one-record manifest independently declares experiment/source/segment identifiers, decoded capture dimensions, and the segment's origin in source presentation seconds. Every annotation must agree with it and pass geometry and timing validation. The example uses synthetic regression data, not game measurements; CI publishes these inputs and the generated SVG as `synthetic-frame-annotations`. The older `plot-frames CSV WIDTH HEIGHT ORIGIN_SECONDS` form remains available but derives identifiers from the first row. Errors go to stderr with a nonzero exit code. See the [extraction protocol](docs/video_extraction.md) for both CSV schemas and calibration limits.

The core model is deliberately dependency-light so it can be audited without a numerical runtime. The simulation uses SI units at its boundary and carries provenance on every game parameter.

For an available local recording, `python scripts/probe-video.py recording.mkv work/recording-timing --source-id YOUR-SOURCE-ID` writes a frame timestamp table, interval SVG, and capture manifest using FFmpeg's `ffprobe`. It does not locate the shell or calibrate playback to game time. See the [video protocol](docs/video_extraction.md#index-an-available-local-recording); CI publishes a decoded synthetic demonstration as `synthetic-video-timing`.

## Model status

The MK64 and Double Dash parameter sets are reduced fitted models. They are useful for deterministic experiments, not claims about proprietary engine constants. Other games are represented in the registry and marked as planned or qualitative. No video-extracted dataset is bundled yet.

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

Every experiment should produce a graphical artifact alongside its tabular output. The current headless representation is SVG, available through `blue-shell plot`. Its spatial axes are labelled in metres and scale independently to fit all positions, including negative positions and stationary trajectories; angles and aspect ratio are not preserved. Gold and pink markers identify start and end.

The figure below is generated output from the five-second nominal MK64 model, with the matching [51-sample CSV](data/export/mk64_nominal.csv) and [revision/tool-version manifest](data/export/mk64_nominal-manifest.txt). All motion in this reduced model is along x, so its spatial trajectory is a horizontal line; it is not a time-versus-distance chart or a gameplay measurement. This snapshot was produced and validated by [Haskell Actions run 49](https://github.com/kazah-png/Blue-shell/actions/runs/50573434512). Later successful runs provide a fresh matching CSV/SVG bundle as a downloadable artifact.

<p align="center">
  <img src="data/export/mk64_nominal.svg" alt="Generated MK64 model trajectory: 51 samples over five seconds, x from 0 to 87.5 metres, y zero" width="560">
</p>

## License

MIT. See [LICENSE](LICENSE).

