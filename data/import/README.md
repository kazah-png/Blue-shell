# Import boundary

Imported observations must contain a stable experiment identifier, game identifier, frame number, elapsed seconds, distance in source units, and an observation note. Source units must never be silently interpreted as metres. The calibration record belongs beside the observation file.

Expected minimum columns:

```text
experiment_id,frame,time_s,distance_units,source_note
```
