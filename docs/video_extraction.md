# Video evidence and extraction protocol

Research priority: roadmap item 6, starting with MK64 and Double Dash. Source discovery began on 2026-12-19. No frame measurements or calibrated parameters have been produced from the sources below. This document defines a manual extraction protocol; an automated video decoder, observation importer, and SQLite experiment store are still planned.

## Source register

| ID | Game | Source | Inspection status | Intended use |
| --- | --- | --- | --- | --- |
| MK64-MANUAL-01 | MK64 | [Nintendo instruction booklet](https://www.nintendo.com/eu/media/downloads/games_8/emanuals/nintendo_8/Manual_Nintendo64_MarioKart64_EN.pdf), printed page 12, PDF page 7 | Official text inspected | Qualitative targeting reference only |
| MKDD-GUIDE-01 | DoubleDash | [Speedrun.com: How to dodge a Blue Shell](https://www.speedrun.com/mkdd/guides/kcu9o) | Guide text inspected | Discovery index for the two videos below |
| MKDD-VIDEO-01 | DoubleDash | [How to dodge blue shells](https://www.youtube.com/watch?v=Diq-u6IdtmI), TJazZ1337 | Metadata and guide reference found; frames not inspected | Candidate dodge and attack sequence |
| MKDD-VIDEO-02 | DoubleDash | [Frame-by-frame guide linked by Eskimojoe365](https://www.youtube.com/watch?v=7HWp7DB1rKI) | Guide reference verified; direct video retrieval unavailable through the text reader | Candidate event timing; edited playback must be checked |

The Nintendo manual describes pursuit of the leading kart and effects on other karts in the shell's path. It does not provide speed, acceleration, physical scale, or a target-lock duration. The community guide identifies footage to investigate; its description is not a measurement. No MK64 video has yet been accepted for quantitative extraction.

Source creators are credited as evidence providers, not repository contributors. Keep links and original annotations in the repository; public availability alone does not establish permission to redistribute complete recordings. Use playable public footage or supplied recordings and record their reuse conditions.

## Admission and provenance

For each candidate, record source ID, URL, creator, access date, game, region/revision, race class, track, kart/characters, mode, hardware or emulator, capture resolution, and known modifications. Mark unavailable information as unknown. Do not infer frame rate or game revision from the title.

Before accepting a segment, inspect its exact start/end timestamps, cuts, replay speed, dropped or repeated frames, camera movement, occlusion, and whether it is an original event or a replay of another segment. Keep replays of the same event in the same statistical group. Unknown timing permits qualitative annotation only; unknown world scale permits image-space measurements only.

For available local media, record its SHA-256 checksum, stream metadata, timestamp time base, decoder version, annotation revision, and repository commit. A checksum identifies the input; it does not establish authenticity. Never substitute a search snippet or transcript for frame inspection.

```mermaid
flowchart LR
  A[Source register] --> B[Inspect footage and timing]
  B --> C[Annotate frames and uncertainty]
  C --> D[Calibrate geometry and scale]
  D --> E[Fit on training clips]
  E --> F[Validate on held-out clips]
  F --> G[Publish tables and figures]
```

## Annotation contract

Store one row per visible observation with `experiment_id`, `source_id`, `segment_id`, `frame_index`, `pts_s`, `elapsed_s`, `shell_x_px`, `shell_y_px`, `uncertainty_px`, `visibility`, `event`, and `note`. `BlueShell.Data` now provides `FrameObservation`, `frameObservationHeader`, and a validated `renderFrameObservation` CSV encoder for this schema, separate from the existing trajectory export. Coordinates use the decoded frame's top-left origin, x to the right and y down. Describe the annotated point, such as the visible shell-body centre, and keep it consistent.

The row encoder rejects blank identifiers, negative frame indices, non-finite numeric values, and negative elapsed time, pixel coordinates, or uncertainty. Source presentation timestamps may be negative because stream origins can be signed. CSV text fields preserve commas, quotes, and line breaks. Only visible observations are encoded; occlusion intervals belong in the segment metadata.

`FrameSegment` records experiment/source/segment identifiers, positive image dimensions, and a finite source-time origin. `renderFrameSegment` checks a nonempty collection against this manifest: identifiers must agree, visible coordinates must be within image bounds, frame indices and presentation times must increase strictly, and elapsed time must equal presentation time minus origin within one microsecond. Frame gaps are allowed without inserting observations. It returns a complete CSV document with a header. These checks do not establish frame rate, camera calibration, or source authenticity. The encoders are not video decoders or CSV importers; their test examples are synthetic and provide no game measurements.

Use decoded presentation timestamps for elapsed time. Only use frame differences divided by frame rate after establishing constant-rate capture without duplicated frames or retiming. Keep source playback time separate from game time. Event labels can include first visible shell, approach, apparent attack transition, impact, dodge, and loss of visibility. Annotate ambiguous events with earliest/latest possible timestamps; do not identify internal target lock from appearance alone.

Do not fill occluded positions with invented observations. If interpolation is needed for plotting, label it explicitly and exclude it from the measurement sample count. Re-annotate a subset independently to estimate coordinate and event-time uncertainty.

## Calibration and fitting

Screen displacement is not world displacement when the camera moves. Retain pixel coordinates until a documented camera/track mapping is available. Ground-plane mapping does not recover the height of an airborne shell. A character's assumed height is an explicit scale assumption, not a measured metre reference.

Start with observable event durations and image-space trajectories. Estimate world speed only after spatial and temporal calibration; propagate both uncertainties. Compare constant-speed, constant-acceleration, and piecewise approach/attack models using residuals and held-out events. Split by original recording/event rather than adjacent frames. Keep MK64 and Double Dash fits separate, and record excluded segments and reasons.

Do not promote the current registry's nominal values to measured or fitted evidence without a dataset and fit report. No video-derived energy or explosive yield is justified by appearance alone.

## Required experiment artifacts

Each accepted experiment must include its source manifest, annotation table, calibration assumptions, fit configuration, residuals, held-out errors, and a reproducible command with tool versions. Publish an SVG or PNG showing observations and the fitted trajectory, plus residuals against time and an event timeline with uncertainty. Label axes and units; show missing intervals and distinguish pixels from world coordinates. Use original plots when redistributing source frames is not permitted.

The first extraction milestone is one auditable clip with timestamped annotations and a matching graphical report. A source list alone does not complete this milestone or validate the current game model.
