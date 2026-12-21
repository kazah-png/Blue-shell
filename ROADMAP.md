# Roadmap

## Available now

- Frame-indexed observations can be imported from CSV and checked against a separate segment manifest. With the optional complete source timing index, `plot-frames` also checks the source ID, decoded frame index, and presentation time before generating an SVG. See the [video extraction protocol](docs/video_extraction.md).
- Local video tools can index presentation timestamps and export selected frames for review. The [README demonstrations](README.md#visual-demonstrations) use synthetic inputs for annotation and timing; they are not gameplay measurements.
- The [Lean project](prover/BlueShell.lean) covers elementary properties. It does not verify the Haskell integrator or floating-point results.

## Next measurement milestone

Follow the [extraction protocol](docs/video_extraction.md) with a local MK64 or Double Dash recording. Keep the source timing index, segment manifest, annotations, and SVG together so the observations can be reproduced. Keep presentation timestamps separate from game-clock calibration: a validated annotation is not yet a calibrated model input.

## Remaining engineering work

1. Evaluate Cassava/Aeson for the import boundary.
2. Replace interval arithmetic with `uncertain` once the dependency set is pinned on GHC 9.6.
3. Add SQLite persistence and Criterion benchmark reports.
4. Evaluate Chart for additional headless plots beyond the existing SVG output.
5. Extend the Lean trusted-boundary proof for the bounded-energy model.
6. Calibrate per-game parameters from reproducible video measurements, beginning with MK64 and Double Dash.
