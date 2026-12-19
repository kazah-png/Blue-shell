# Integration smoke scenarios

The command-line smoke path is:

```text
blue-shell validate
blue-shell simulate MK64 5 0.1
blue-shell export
```

The expected invariant is that the simulation emits its initial state and advances monotonically in time. The executable remains deterministic for fixed arguments.
