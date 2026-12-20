# Integration smoke scenarios

The command-line smoke path is:

```text
blue-shell validate
blue-shell simulate MK64 5 0.1
blue-shell export
blue-shell plot > trajectory.svg
```

The expected invariant is that the simulation emits its initial state and advances monotonically in time. The executable remains deterministic for fixed arguments.

CI also runs `bash scripts/export-nominal.sh` followed by
`python3 tests/integration/trajectory-artifacts.py work/nominal-experiment`.
This verifies the matching 51-row CSV and 51-point SVG against the independent
constant-acceleration formula, checks every point lies inside the chart, and
publishes both with their revision/tool-version manifest. These are nominal
model results, not gameplay measurements.
