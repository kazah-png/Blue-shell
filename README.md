# BLUE-SHELL

![Blue Shell computational research icon](https://raw.githubusercontent.com/kazah-png/Blue-shell/main/assets/blue-shell-icon.svg)

BLUE-SHELL is a Haskell computational research platform for explicit, reproducible models of the Spiny Shell across the Mario Kart series.

The initial implementation provides a typed game registry, provenance-aware parameters, a pure fourth-order Runge–Kutta trajectory integrator with per-game acceleration, a thermodynamic energy budget, uncertainty intervals, conjecture evaluation, experiment records, and a command-line executable.

## Quick start

```text
cabal build all
cabal test all
cabal run blue-shell -- simulate --game MK64 --seconds 5 --step 0.1
```

The current CLI accepts `simulate`, `validate`, `conjecture`, `export`, `version`, and `help`. For example:

```text
cabal run blue-shell -- simulate MK64 5 0.1
cabal run blue-shell -- export > trajectory.csv
cabal run blue-shell -- plot > trajectory.svg
```

The core model is deliberately dependency-light so it can be audited without a numerical runtime. The simulation uses SI units at its boundary and carries provenance on every game parameter.

## Model status

The MK64 and Double Dash parameter sets are reduced fitted models. They are useful for deterministic experiments, not claims about proprietary engine constants. Other games are represented in the registry and marked as planned or qualitative. No video-extracted dataset is bundled yet.

The thermodynamic module is an assumption ledger: it computes kinetic energy, convective and radiative heat loss, entropy production, and an energy partition estimate. It is not a measurement of an in-game explosion.

## Known limitations

The current environment used to prepare this checkout did not provide GHC, Cabal, Lean, Ormolu, or HLint, so those checks must be run on a Haskell development machine. External packages such as `dimensional`, `uncertain`, `sqlite-simple`, and `Chart` are intentionally not required by the first executable slice; their integration is recorded in `ROADMAP.md`. The repository does not yet include extracted video observations or a formal Lean proof.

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

Every experiment should produce a graphical artifact alongside its tabular output. The current headless representation is SVG, available through `blue-shell plot` and illustrated in `data/export/mk64_nominal.svg`.

![MK64 nominal trajectory fixture](data/export/mk64_nominal.svg)

## License

MIT. See [LICENSE](LICENSE).


