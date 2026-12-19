# BLUE-SHELL

<img src="assets/blue-shell-icon.svg" alt="Blue Shell computational research icon" width="160" height="160">

BLUE-SHELL is a Haskell computational research platform for explicit, reproducible models of the Spiny Shell across the Mario Kart series.

The initial implementation provides a typed game registry, provenance-aware parameters, a pure fourth-order Runge–Kutta trajectory integrator with per-game acceleration, a thermodynamic energy budget, uncertainty intervals, conjecture evaluation, experiment records, and a command-line executable.

## Quick start

```text
cabal build all
cabal test all
cabal run blue-shell -- simulate MK64 5 0.1
```

The current CLI accepts `simulate`, `validate`, `conjecture`, `export`, `plot`, `version`, and `help`. For example:

```text
cabal run blue-shell -- simulate MK64 5 0.1
cabal run -v0 blue-shell -- export > trajectory.csv
cabal run -v0 blue-shell -- plot > trajectory.svg
```

Simulation arguments are positional: `GAME SECONDS STEP`. Game identifiers are `MK64`, `DoubleDash`, `DS`, `Wii`, `7`, `8`, and `World`. Use a nonnegative integer duration and a finite positive step; input validation is currently limited. The five-second example above emits 51 samples (including the initial state) and a final distance of approximately 87.5 metres under constant acceleration of 7 m/s² from rest.

The `-v0` option suppresses Cabal's normal output when redirecting CSV or SVG. Currently, `export` produces only the initial state and the 0.1-second state, while `plot` renders a five-second simulation. These commands do not yet accept scenario arguments or produce matching datasets.

The core model is deliberately dependency-light so it can be audited without a numerical runtime. The simulation uses SI units at its boundary and carries provenance on every game parameter.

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

Every experiment should produce a graphical artifact alongside its tabular output. The current headless representation is SVG, available through `blue-shell plot`. The image below, `data/export/mk64_nominal.svg`, is a hand-authored presentation fixture, not generated simulation output or measured data. The current plot command uses a fixed viewport that may clip longer trajectories.

<img src="data/export/mk64_nominal.svg" alt="MK64 nominal trajectory fixture" width="560">

## License

MIT. See [LICENSE](LICENSE).
