# Trajectory integration

`BlueShell.Physics` integrates a state containing time, planar position, and planar velocity. `rk4Step` evaluates four derivatives and combines them with weights `(1, 2, 2, 1)`. The default per-game acceleration is derived from the registry's fitted acceleration parameter and is intentionally simple: it provides a deterministic baseline for later homing and pursuit models.

The baseline is validated by package tests for forward motion and sample-count preservation. It is not yet calibrated against frame-extracted observations.
