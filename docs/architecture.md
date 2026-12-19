# Architecture

The platform is split into packages so the pure model can be reused by storage, visualization, and command-line layers. `blue-shell-core` owns domain types and the game registry. `blue-shell-physics` integrates state derivatives. `blue-shell-thermo` computes an energy ledger. `blue-shell-measure` handles intervals and scaling. `blue-shell-conjecture` evaluates hypotheses. The remaining packages are adapters.

The trusted boundary is intentionally narrow: simulation inputs and outputs are plain records; no external file or game-engine state is treated as authoritative.

