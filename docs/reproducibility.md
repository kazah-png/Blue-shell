# Reproducibility

An experiment record contains a stable identifier, game identifier, random seed, source commit, and trajectory observations. The command-line export is deterministic for fixed arguments. A complete run should additionally record the GHC version, operating system, hardware, and extraction frame rate in its experiment metadata.

The bundled MK64 CSV is a schema fixture, not a measured dataset. It exists to test import and export boundaries while the video-observation protocol is being developed.


