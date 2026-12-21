# Video evidence and extraction protocol

Research priority: roadmap item 6, starting with MK64 and Double Dash. Source discovery began on 2026-12-19. No accepted decoded-frame coordinate measurements or calibrated parameters have been produced from the sources below; exploratory HUD readings are recorded separately. This document defines a manual annotation protocol. A Haskell CSV boundary, local-video timestamp indexer, and selected-frame extractor with a review gallery are available; automatic shell tracking and a SQLite experiment store are still planned.

## Source register

| ID | Game | Source | Inspection status | Intended use |
| --- | --- | --- | --- | --- |
| MK64-MANUAL-01 | MK64 | [Nintendo instruction booklet](https://www.nintendo.com/eu/media/downloads/games_8/emanuals/nintendo_8/Manual_Nintendo64_MarioKart64_EN.pdf), printed page 12, PDF page 7 | Official text inspected | Qualitative targeting reference only |
| MK64-VIDEO-01 | MK64 | [Mario Kart 64 Spiny Shell Experiment](https://www.youtube.com/watch?v=-4-dczS7wrE), KingKool2099 | Four paused player views inspected on 2026-12-20; split-screen held-item setup | Qualitative held-item/contact example; not admitted for flight-speed fitting |
| MK64-GUIDE-01 | MK64 | [MK64 150cc Skips](https://beckabney.com/mk64/basicskips.html), Beck Abney | Luigi Raceway section inspected on 2026-12-21 | Discovery reference; version/strategy claims are not measurements |
| MKDD-MANUAL-01 | DoubleDash | [Nintendo booklet scan, Australian edition](https://snolli.fr/dwl/gamelist/docs/Mario%20kart%20double%20dash.pdf), third-party mirror | Cover and PDF pages 3 and 9 visually inspected on 2026-12-21 | Documentary targeting/mode reference; no numerical calibration |
| MK64-VIDEO-02 | MK64 | [150cc All Cups (Skips) Shortcut Speedrun 27:17](https://www.youtube.com/watch?v=Vo5hpKkGC6s), Beck Abney | Playback and paused HUD/contact views inspected on 2026-12-21 | Candidate for event annotation; not yet calibrated or admitted for flight fitting |
| MKDD-GUIDE-01 | DoubleDash | [Speedrun.com: How to dodge a Blue Shell](https://www.speedrun.com/mkdd/guides/kcu9o) | Guide text inspected | Discovery index for the two videos below |
| MKDD-VIDEO-01 | DoubleDash | [How to dodge blue shells](https://www.youtube.com/watch?v=Diq-u6IdtmI), TJazZ1337 | Playback verified and three paused views inspected; edited timing detected | Qualitative evidence; not admitted for speed calibration |
| MKDD-VIDEO-02 | DoubleDash | [MKDD - Step by Step Blue Shell Dodge Tutorial](https://www.youtube.com/watch?v=7HWp7DB1rKI), Eskimo Joe | Browser playback verified; sampled gameplay hold and controller inset inspected | Qualitative input/attack reference; not admitted for direct timing calibration |

The Nintendo manual describes pursuit of the leading kart and effects on other karts in the shell's path. It does not provide speed, acceleration, physical scale, or a target-lock duration. The community guide identifies footage to investigate; its description is not a measurement. No MK64 video has yet been accepted for quantitative extraction.

Structured video records live in [`data/sources/`](../data/sources/). The Double Dash records were transcribed on 2026-12-21 from the direct-inspection notes below, retaining their original 2026-12-19 inspection dates; this is persistence of existing observations, not a new inspection. `numerical_annotations` counts accepted decoded-frame coordinate rows, excluding exploratory HUD readings and synthetic examples. Manuals and discovery guides remain in the table above and are not counted as inspected video records.

The [source overview SVG](../assets/video-evidence.svg) is generated from these JSON declarations with `python scripts/source-overview.py`. CI runs the same command with `--check` to detect a stale figure and basic field/identifier errors. It summarizes declared admission and flight-fit eligibility; it does not independently approve a dataset or verify provenance. If a record changes, regenerate and commit the figure alongside it. Counts of source records are not counts of independent trials.

The [SQLite source catalog](source_catalog.md) provides an optional queryable snapshot of those same JSON records, preserving their full contents alongside indexed summary fields, a matching SVG and a manifest. JSON remains the maintained source register. This catalog is not the planned experiment/annotation store and does not change any source's admission.

## First visual inspection: MKDD-VIDEO-01

Inspected on 2026-12-19 through the public YouTube player after a pre-roll advertisement. The page identifies TJazZ1337, publication date 2008-01-22, and a displayed content duration of 1:55. Three paused views of the content were inspected directly. The times below are approximate whole-second player labels, not decoded presentation timestamps or exact frame indices. No source frames are redistributed here.

| Player position | Direct visual observation | Consequence for extraction |
| --- | --- | --- |
| About 0:23 | Kart drifting with blue wheel sparks; blue-shell warning icon near the bottom; HUD clock reads approximately 01:57.850 | Warning icon is not the shell's position; do not track it as a moving object |
| About 0:28 | Large blue winged shell visible beside/above the kart; instructional text overlays much of the scene; HUD clock reads approximately 01:58.436 | Body centre is partially obscured; source playback and game clock do not advance at the same rate |
| About 0:34 | Different, brightly lit track scene; HUD clock reads approximately 00:41 | Treat the transition as an edit and start a different segment; exact cut position is unlocalized |

The first two sampled player positions are roughly five seconds apart, while their displayed game clocks differ by less than one second. This establishes that a one-to-one mapping from player time to game time is unsuitable for this interval. These sparse screenshots do not distinguish slow playback from inserted holds or locate every edit. Do not infer a single retiming factor for the complete video.

```mermaid
flowchart LR
  A[Approx. 0:23: warning icon] --> B[Approx. 0:28: shell and text overlay]
  B --> C[Approx. 0:34: different scene]
  A -. timing mismatch .-> B
  B -. segment boundary required .-> C
```

Admission result: accepted as directly inspected qualitative footage; not accepted as a calibrated trajectory or event-duration dataset. Resolution, decoded timestamps, frame rate, game revision, spatial scale, and retiming remain unverified. No `FrameObservation` rows are fabricated from player labels or screenshot coordinates. See the [persistent source record](../data/sources/mkdd-video-01.json).

## Second visual inspection: MKDD-VIDEO-02

Inspected on 2026-12-19 using the public YouTube player. The visible page identifies Eskimo Joe, publication date 2015-08-19, and a displayed duration of about 12:19. The content includes gameplay and a separate controller-camera inset. Sampled views, rather than the complete recording, were inspected.

The chapter navigation locates drift preparation at 1:08, mini-turbo charging at 2:16, dodge execution at 5:44, success review at 7:57, and aftermath discussion at 9:54. These are navigation aids, not measured boundaries of game events.

| Player position | Direct visual observation | Admission consequence |
| --- | --- | --- |
| About 1:13 | Gameplay on the right, separate inset on the left; readable race clock around 01:46 | Multiple coordinate regions require an explicit gameplay crop |
| About 5:51 | Kart, blue drift sparks and part of the blue shell visible; race clock around 01:48 | Candidate qualitative approach image; subtitles and controls obscure part of the view |
| About 5:56 | Same apparent gameplay pose and unchanged displayed race clock; controller inset and subtitles differ | This sampled pair contains a gameplay hold or repeat; player elapsed time is not game elapsed time |

```mermaid
flowchart LR
  A[Player about 5:51] --> B[Player about 5:56]
  A --> C[Same apparent game pose and clock]
  B --> C
  C --> D[Separate playback time from game time]
```

The changing inset confirms that playback progressed even while the sampled gameplay image stayed fixed. The two samples do not prove that every intervening frame is identical or locate the hold boundaries. Do not fit speed to their five-second player-time difference, assume the whole tutorial has one slowdown factor, or count duplicate game states as independent observations. A controller demonstration is not a synchronized input log unless its synchronization is established separately.

Admission result: both candidate tutorials are now playable and directly inspected as qualitative evidence. Neither has a calibrated temporal mapping or accepted numerical trajectory annotations. For the next extraction attempt, prioritize an uninterrupted original gameplay clip with readable race time; isolate replays, captions and commentary holds before recording frame observations. Revisit these tutorials for event ordering and visual cues rather than assigning engine timing constants from them.

The [persistent record for MKDD-VIDEO-02](../data/sources/mkdd-video-02.json) preserves the sampled hold/repeat and its limits separately from the other tutorial.

Source creators are credited as evidence providers, not repository contributors. Keep links and original annotations in the repository; public availability alone does not establish permission to redistribute complete recordings. Use playable public footage or supplied recordings and record their reuse conditions.

## Admission and provenance

### Double Dash documentary reference: MKDD-MANUAL-01

The [booklet scan](https://snolli.fr/dwl/gamelist/docs/Mario%20kart%20double%20dash.pdf#page=9) describes leader pursuit, an impact blast affecting nearby karts, and exclusion from Battle mode on printed page 17. Printed page 5 discusses 50/60 Hz display selection. The cover identifies `IM-DOL-GM4P-AUS`; this is a third-party copy of a Nintendo publication, not a Nintendo-hosted download. The [reference record](../data/references/mkdd-manual-01.json) preserves inspected pages and the downloaded file's checksum. No scan pages are redistributed in the repository.

Treat the item description as a qualitative hypothesis to check against footage, not a precise geometric path, collision rule, unavoidable-hit claim, or parameter estimate. A visible blast needs an operational event definition before timing it. Keep documentary references in `data/references/`; they are not additional videos or trials in the overview and SQLite video-source catalog.

```mermaid
flowchart LR
  A[Documented edition capabilities] --> B[Record actual source edition and selected display mode]
  B --> C[Inspect capture conversion and decoded PTS]
  C --> D[Establish mapping to running game clock]
  D --> E[Evaluate justified event windows]
```

This is a provenance decision diagram, not a measurement timeline. Keep display mode, decoded video timestamps and running HUD time as separate metadata. Do not assign a video's display mode from this booklet's regional code, equate a display frequency with encoded frames per second, or infer the game's internal simulation tick rate. Capture conversion, repeated images and editing still need review. The two registered Double Dash videos retain unknown display modes and remain qualitative-only; their current evidence does not establish a source-to-game clock mapping.

### MK64 clock-visible contact candidate: MK64-VIDEO-02

Discovered through the Luigi Raceway section of [Beck Abney's skips guide](https://beckabney.com/mk64/basicskips.html). Its link near 0:29 is a navigation hint, not a verified event timestamp. The public video page identifies Beck Abney, publication date 2015-08-05, and a displayed length of 31:50. The title's 27:17 denotes the run claim, not the uploaded video's duration. The title says 150cc and the guide places the strategy under US-version advice; neither identifies a verified cartridge revision or capture platform.

On 2026-12-21, playback after the advertisement and paused samples were inspected, with finer player stepping near a contact candidate. Toad is visible in gameplay on the right; split timers and a controller-input graphic occupy the left. The guide's LR identification, split label and scenery are consistent with Luigi Raceway, but no track-selection screen was inspected. The [source record](../data/sources/mk64-video-02.json) preserves selected observations as HUD text, not `FrameObservation` rows.

| Approximate player label | Visible HUD label/text | Direct observation and consequence |
| --- | --- | --- |
| 0:27 | `TIME 00:13.46`, lap 1/3 | Running clock on the approach to the start/finish straight |
| 0:31 | `LAP 00:16.29`, lap 2/3 | HUD temporarily displays a lap result; do not use it as the running race clock |
| 0:32 | `TIME 00:18.43`, lap 2/3 | Running race-time display has returned |
| 0:41 | `TIME 00:27.89` | Spiny-shell icon in the item slot; this is not the body's position |
| 0:56 | `TIME 00:42.79` | Spiny-shell item icon still visible before the contact setup |
| 1:01 | `TIME 00:47.29` | Spiny shell body left of the kart; green-shell icon in the slot |
| 1:01 | `TIME 00:48.06` | Shell-shaped object ahead/right near the verge; no large orange burst visible |
| 1:01 | `TIME 00:48.09` | Small yellow/orange effect at the kart; possible onset for closer review |
| 1:01 | `TIME 00:48.13` and `00:48.16` in separate samples | Clear orange impact-like effect and visible spiny shell beside the kart |
| 1:02 | `TIME 00:48.29` | Kart overturned and airborne alongside the wall |

```mermaid
flowchart LR
  A["TIME 00:47.29<br/>Shell body beside kart"] --> B["TIME 00:48.06<br/>No large orange burst"]
  B --> C["TIME 00:48.13<br/>Orange effect and spiny shell"]
  C --> D["TIME 00:48.29<br/>Kart airborne by wall"]
```

This diagram records sampled visual ordering, not a trajectory or a time-scaled plot. The HUD labels `00:48.06` through `00:48.16` provide an exploratory window for reviewing the visible effect. They do not measure an internal collision duration, and their displayed hundredths are not a calibrated error bound. Multiple distinct samples have the same whole-second player label. Player stepping was used for navigation; its command count is not a verified decoded-frame count.

Admission: inspected qualitative evidence and a concrete candidate for event annotation. The exact release, object identity through the item-slot changes, first effect frame, repeated frames, camera motion, source PTS, pixel geometry and race-clock mapping still require review. The visible spiny body and impact-like effect support prioritizing this window; they do not establish that the shell alone caused the wall-crossing jump or reveal an internal targeting rule. No complete source clip or source images were downloaded or redistributed, and no numerical coordinate rows or fitted parameters were added. The full recording and local continuity remain unverified.

### Distinguish the clocks before temporal calibration

Record the HUD mode (`TIME`, `LAP`, results, or unreadable) beside each manually read clock anchor. Exclude temporary lap-result displays from running-clock calibration; a changed number or held lap display does not by itself establish an edit or frozen gameplay. Keep the public player's time, the game's running HUD clock and every external run/split timer in separate fields. A controller-input overlay is not a synchronized input log without independent evidence. Establish frame-to-clock correspondence on a decoded, continuous segment before fitting a rate or converting the exploratory window above into a numerical event bound.

### MK64 held-item inspection: MK64-VIDEO-01

The public player identifies KingKool2099, publication date 2008-05-27, and a displayed length of 2:41. The creator describes real N64 hardware without cheats; this is an author claim, not independently verified hardware provenance. Four paused views were inspected on 2026-12-20 after the advertisement. Positions below are approximate player labels, not decoded timestamps. The [source record](../data/sources/mk64-video-01.json) preserves that distinction.

| Player position | Visible evidence | Extraction consequence |
| --- | --- | --- |
| About 0:11 | Two stacked player views; Peach first, Luigi second; both display lap 1/3; instructional overlay | Record viewport identity and exclude overlay regions |
| About 1:20 | Blue spiny shell immediately behind Peach's kart; Peach lap 2/3, Luigi lap 1/3 | Treat as a held-item candidate, not free-flight motion |
| About 1:53 | Lower view shows Peach and the shell ahead of Luigi; text covers part of the upper view | Keep the two camera coordinate systems separate |
| About 2:25 | Shell remains behind Peach; lower view shows Luigi's kart tilted in the air | Contact/recovery candidate; exact contact instant and cause require adjacent-frame review |

No readable race clock was available in these sampled views. Sparse inspection does not establish uninterrupted footage, playback-rate fidelity, or the absence of repeated images. Hardware revision, capture frame rate, decoded timing, and world scale remain unverified. No source frames were downloaded or redistributed, and no numerical observations were inferred. Admission: qualitative evidence only; not a calibrated flight dataset.

### Separate held objects from released trajectories

A visible shell is not automatically a launched shell. Record the observable state (`held`, `released`, `contact_candidate`, or `unknown`) in segment notes before fitting. Held-object screen motion is coupled to the kart and camera, and must not enter the free-flight acceleration sample. Confirm a release with adjacent frames; when the transition is obscured, retain an uncertainty interval or leave the state unknown. The existing CSV `event` and `note` fields can carry these labels, but the importer does not infer or enforce them.

```mermaid
flowchart TD
  A[Visible shell in selected player viewport] --> B{Release independently visible?}
  B -->|Yes| C[Candidate released segment]
  B -->|No: held or ambiguous| D[Held or unknown state; exclude from flight fit]
  C --> E[Inspect timing, edits, camera and world scale]
  E --> F{Calibration established?}
  F -->|No| G[Qualitative or image-space evidence only]
  F -->|Yes| H[Eligible for a documented flight fit]
```

This is an admission decision diagram, not a reconstruction of the video's trajectory. Split-screen views of the same interaction are dependent observations, not two independent experimental trials. Assign separate viewport/crop identities, preserve their transforms to the decoded image, and keep both views in the same original-event group when splitting training and validation data.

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

### Index an available local recording

With Python 3 and FFmpeg's `ffprobe` installed, run:

```text
python scripts/probe-video.py recording.mkv work/recording-timing --source-id YOUR-SOURCE-ID
```

The output directory must be new. The script selects the first video stream excluding attached pictures (`V:0`), decodes its frame metadata using [ffprobe](https://ffmpeg.org/ffprobe.html), and requires an integer PTS for every frame. It computes seconds as PTS multiplied by the stream's rational time base, not frame index divided by an advertised frame rate. Signed source timestamps and variable intervals are supported. Missing, duplicate or decreasing PTS, changing decoded dimensions, decoder errors, and absent frames reject the input; no timestamps are guessed or sorted to repair it. The subprocess limit is three minutes; use short clips, as frame metadata is held in memory.

The bundle contains `frames.csv` (decoded index, integer PTS, source seconds, elapsed seconds, and successive intervals), `timing.svg` (intervals in milliseconds), and `manifest.json` (source identifier, file checksum, decoder version/options, geometry, time base, and script checksum). New bundles also record the CSV and SVG checksums under `artifact_sha256`. Integer PTS and the rational time base preserve exact timing; decimal CSV values use 30 significant digits. Elapsed time starts at the first decoded frame, which is not necessarily the event or annotation-segment origin. The first delta is blank; a one-frame clip has no interval. The indexer refuses to overwrite an existing output directory and checks that the source checksum remains unchanged during decoding.

This timing table is not `FrameObservation` CSV: it contains no shell coordinates, event labels, or uncertainty estimates. It neither finds cuts nor detects repeated images, slow playback, camera motion, display rotation, or pixel-aspect corrections. Equal timestamp intervals do not establish unique game states or calibration to the race clock. Keep the source register and manual visual checks; decide segment boundaries and the annotated coordinate system separately. No source frames are exported by this command.

CI generates a two-second, 5-fps synthetic test clip and checks all ten timestamps against the known schedule. Its `synthetic-video-timing` artifact includes the generated test clip, timing CSV/SVG, manifest, and reproduction commands. Tests also cover signed/variable timestamps and invalid input. This synthetic fixture is not evidence about MK64 or Double Dash.

### Extract selected images for visual review

For a local recording you are permitted to process, choose up to 24 strictly increasing, zero-based decoded frame indices:

```text
python scripts/extract-video-frames.py recording.mkv work/recording-frames --source-id YOUR-SOURCE-ID --frames 0 3 9
```

The command runs the timing indexer first, then uses FFmpeg's [select and showinfo filters](https://ffmpeg.org/ffmpeg-filters.html#showinfo) to export the chosen images. It preserves source timestamps with `-copyts`, disables automatic rotation, and uses passthrough output timing to avoid frame-rate resampling. Every selected image's decoded PTS and time base must agree with the timing index. Image count, PNG dimensions, and the unchanged source checksum are checked before the bundle is copied into a new destination. Duplicate, descending, negative, and out-of-range indices fail without creating the destination. Decoder failures also prevent publication; a filesystem error during the final copy can leave a partial directory, which must not be treated as an accepted bundle.

The bundle includes the timing CSV/SVG/manifest, `images/` containing RGB24 PNG files, `extraction.json` mapping each filename to its original decoded frame index, integer PTS, source/elapsed seconds and image checksum, and `gallery.html` for local visual review. Image filenames use selection order, **not** source frame index; consult the manifest. The extraction manifest also records tool versions, options, script checksum, and the checksum of the timing manifest. Both decodes have three-minute limits and inspect the whole clip; use short recordings.

Open the gallery from the extracted directory, retaining its `images/` subdirectory. Images preserve decoded dimensions without cropping, resizing, autorotation or pixel-aspect correction, so they may differ from a player's display. RGB conversion is documented and is not a lossless copy of the source's encoded pixel samples. Gallery thumbnails are scaled for display; annotate the full-resolution image in decoded coordinates. This step does not infer a shell centre, release event, game clock, camera calibration, or redistribution rights. Its status remains `extracted_pending_visual_review`. The timing manifest describes the indexer alone; `extraction.json` describes the exported images. Keep real source images local unless their reuse conditions permit publication.

CI's `synthetic-video-frames` artifact demonstrates this workflow using a generated clip with nonzero starting PTS and variable frame intervals. Frames 0, 3 and 9 correspond to source seconds 1, 1.75 and 5.95. Tests compare all three PNGs against the matching raw RGB images from an independent full decode, check timing and checksums, and reject invalid selections and overwrites. The artifact includes the generated source clip, gallery, timing plot, both manifests and reproduction instructions; none is gameplay evidence.

### Verify a saved bundle before annotation

With Python 3.9 or later, verify the local source and a saved timing bundle without decoding it again:

```text
python scripts/verify-video-bundle.py recording.mkv work/recording-timing --source-id YOUR-SOURCE-ID
python scripts/verify-video-bundle.py recording.mkv work/recording-frames --source-id YOUR-SOURCE-ID --with-images
```

Use the source ID expected from the register. Both forms check the source checksum, the stored CSV/SVG checksums, consecutive zero-based indices, increasing integer PTS, frame count/endpoints, and every timestamp's correspondence to the manifest's rational time base. Decimal strings must match the indexer's canonical 30-significant-digit output; this is a check of the generated bundle, not a permissive importer for hand-edited tables. Renaming or relocating the source is allowed when its bytes still match. Older bundles without `artifact_sha256` must be regenerated in a new directory; the historical README snapshots remain examples of their earlier format.

`--with-images` additionally requires `extraction.json`, checks its binding to the timing manifest and source, and verifies all selected PNG checksums, selection order and frame-to-time mappings. It reads each PNG signature and IHDR header and requires its width and height to match the positive integer dimensions in the timing manifest. A resized image is rejected even if its stored checksum has been updated. Without that flag, images are not checked, even if they are present. Files referenced by the checks must resolve inside the bundle directory. The command reads files only, writes a JSON report to stdout on success, and emits stderr with a nonzero exit status on failure. The report lists the checks, number of frames/images, source and manifest checksums, and verifier-script checksum. It does not update admission status.

```mermaid
flowchart LR
  A[Local source video] --> B[Source checksum check]
  C[Timing manifest and CSV] --> D[Exact PTS and decimal-time correspondence]
  C --> E[Stored CSV and timing SVG checksums]
  F[Extraction manifest] --> G[Selected PNG checksums, header geometry and frame mapping]
  C --> G
  B --> H[Stored-file consistency report]
  D --> H
  E --> H
  G --> H
```

Checksums detect mismatched stored files; they do not prove source authenticity, authorship, or truthful metadata. The PNG header check does not validate all chunks, CRCs or pixel data, nor detect an altered image that retains the same dimensions and has an updated checksum. This command does not re-run the decoder, verify the plot's meaning or the shell's location, establish game-clock calibration, or check gallery HTML and unrelated extra files. Keep the original manifests and code revision, inspect the images, and record calibration separately. CI's synthetic timing and frame artifacts include `verification.json`; regression tests reject changed source/CSV/SVG/PNG bytes, mixed manifests, wrong source IDs, invalid image references and inconsistent rational timestamps. They also replace a selected synthetic image with an independently resized PNG (160 x 90 to 80 x 46), update its checksum, and require a geometry-specific rejection; a non-image replacement with an updated checksum must fail the header check.

Store one row per visible observation with `experiment_id`, `source_id`, `segment_id`, `frame_index`, `pts_s`, `elapsed_s`, `shell_x_px`, `shell_y_px`, `uncertainty_px`, `visibility`, `event`, and `note`. `BlueShell.Data` now provides `FrameObservation`, `frameObservationHeader`, and a validated `renderFrameObservation` CSV encoder for this schema, separate from the existing trajectory export. Coordinates use the decoded frame's top-left origin, x to the right and y down. Describe the annotated point, such as the visible shell-body centre, and keep it consistent.

The row encoder rejects blank identifiers, negative frame indices, non-finite numeric values, and negative elapsed time, pixel coordinates, or uncertainty. Source presentation timestamps may be negative because stream origins can be signed. CSV text fields preserve commas, quotes, and line breaks. Only visible observations are encoded; occlusion intervals belong in the segment metadata.

`FrameSegment` records experiment/source/segment identifiers, positive image dimensions, and a finite source-time origin. `renderFrameSegment` checks a nonempty collection against this manifest: identifiers must agree, visible coordinates must be within image bounds, frame indices and presentation times must increase strictly, and elapsed time must equal presentation time minus origin within one microsecond. Frame gaps are allowed without inserting observations. It returns a complete CSV document with a header. These checks do not establish frame rate, camera calibration, or source authenticity. Test examples are synthetic and provide no game measurements.

Persist this independent declaration with `renderFrameSegmentManifest` and read it with `BlueShell.Data.Csv.parseFrameSegmentManifest`. The manifest CSV requires exactly one record and this exact header:

```csv
experiment_id,source_id,segment_id,width_px,height_px,origin_s
synthetic-smoke,synthetic-source,segment-a,640,480,1.0
```

This example matches the synthetic regression fixture, not a video source. Identifiers support quoted commas, quotes, and line breaks; the parser accepts LF/CRLF and an optional BOM. Dimensions must be positive integers, origin must be finite (signed origins are allowed), and identifiers must not be blank. Keep source URLs, capture provenance, retiming notes, and calibration assumptions in the source register: this small geometry manifest does not replace that evidence.

Prefer `blue-shell plot-frames observations.csv segment.csv > annotations.svg`. It checks all observation identities against the saved manifest instead of accepting the first row's identifiers as the declaration. Store both CSV inputs beside the SVG so the plot can be recreated without reconstructing arguments from a shell history.

When a decoded timing bundle is available, also supply its complete `frames.csv`:

```text
blue-shell plot-frames observations.csv segment.csv work/recording-timing/frames.csv > annotations.svg
```

`BlueShell.Data.Csv.parseFrameTimings` reads the indexer's exact six-column header. `BlueShell.Data.Timing.validateFrameTimings` requires a nonempty, single-source table with consecutive indices starting at zero, increasing integer PTS and source seconds, finite nonnegative elapsed times relative to the first row, and positive matching deltas after the initial blank. CSV quoting, BOM and CRLF are supported. Signed source origins and variable frame intervals remain valid. Supply the complete decoded index, not a renumbered selection or a table with missing rows.

`validateObservationTimings` first validates the annotation segment, then checks that its source ID matches the timing table and every annotated frame exists with matching source presentation seconds. Decimal comparisons allow one microsecond, consistent with the segment boundary. The annotation segment may have a later origin than the recording; its elapsed times need not equal the source index's elapsed times. Unannotated frames may be skipped. Failed checks produce stderr and a nonzero exit status without SVG output; valid data produces the same plot as the existing forms.

```mermaid
flowchart LR
  A[Complete decoded timing CSV] --> D[Match source, frame index and source seconds]
  B[Visible annotation CSV] --> D
  C[Independent segment declaration] --> D
  D -->|Consistent| E[Annotation SVG with uncertainty rings]
  D -->|Mismatch or missing frame| F[Reject without a plot]
```

This is a consistency check against a supplied decimal table, not a check of the actual recording, source checksum, rational tick-to-second mapping, image dimensions against the decoder, or the shell's visible location. Retain the timing/extraction manifests and verify provenance separately. It does not calibrate game time or infer world coordinates. CI tests source/time/index mismatches that still pass the ordinary segment checks, and includes the synthetic timing table with the annotation CSV, segment declaration and resulting SVG in `synthetic-frame-annotations`.

`BlueShell.Data.Csv.parseFrameObservations` imports the exact twelve-column header and visible rows into Haskell records. It handles quoted commas, doubled quotes, embedded line breaks, LF/CRLF record separators, and an optional leading Unicode BOM. It rejects missing observations, malformed quoting, unexpected headers or column counts, unsupported visibility, and invalid row values. Apply `renderFrameSegment` or `frameObservationSvg` with the capture manifest after parsing to enforce segment-level constraints. CSV import does not decode video, infer frame rate, or establish that a source was inspected.

Use decoded presentation timestamps for elapsed time. Only use frame differences divided by frame rate after establishing constant-rate capture without duplicated frames or retiming. Keep source playback time separate from game time. Event labels can include first visible shell, approach, apparent attack transition, impact, dodge, and loss of visibility. Annotate ambiguous events with earliest/latest possible timestamps; do not identify internal target lock from appearance alone.

For two justified event windows on the same clock, `BlueShell.Measure.eventDurationChecked` returns the shortest/longest duration from their endpoints, accepting signed source origins and rejecting overlapping/reversed windows or invalid numeric ranges. See the [synthetic examples and endpoint diagram](event_timing.md). This does not infer a window from selected frames or turn source time into game time; persist the supporting decoded indices, PTS and event definitions separately.

Do not fill occluded positions with invented observations. If interpolation is needed for plotting, label it explicitly and exclude it from the measurement sample count. Re-annotate a subset independently to estimate coordinate and event-time uncertainty.

## Calibration and fitting

Screen displacement is not world displacement when the camera moves. Retain pixel coordinates until a documented camera/track mapping is available. Ground-plane mapping does not recover the height of an airborne shell. A character's assumed height is an explicit scale assumption, not a measured metre reference.

When a scalar spatial scale is justified, `BlueShell.Measure.convertDistanceChecked` supports signed displacement ranges and rejects invalid intervals, nonpositive scale, overflow and endpoint underflow to zero. It evaluates all four endpoint products, including negative movement. See the [synthetic examples and arithmetic diagram](calibration_intervals.md); the result is an ordinary floating-point range, not a certified or statistical uncertainty bound.

Start with observable event durations and image-space trajectories. Estimate world speed only after spatial and temporal calibration; propagate both uncertainties. Compare constant-speed, constant-acceleration, and piecewise approach/attack models using residuals and held-out events. Split by original recording/event rather than adjacent frames. Keep MK64 and Double Dash fits separate, and record excluded segments and reasons.

Do not promote the current registry's nominal values to measured or fitted evidence without a dataset and fit report. No video-derived energy or explosive yield is justified by appearance alone.

## Required experiment artifacts

`BlueShell.Viz.frameObservationSvg` now renders a validated `FrameSegment` and its visible observations as SVG in the capture's native pixel coordinates. Gold points mark annotations and blue rings show the supplied pixel uncertainty, clipped at capture bounds. The origin is top-left with x right and y down; frame gaps are left unconnected. Source/segment labels are escaped for XML, and each point includes a frame/time/uncertainty tooltip. Invalid or empty segments return an error. This function produces an image-space annotation plot, not a calibrated world trajectory, fit report, or video overlay.

All CLI forms combine CSV import, segment validation, and SVG rendering. The legacy `blue-shell plot-frames CSV WIDTH HEIGHT ORIGIN_SECONDS` uses identifiers from the first row and checks all remaining rows against them; users must separately confirm these identifiers against their source register. The preferred `blue-shell plot-frames CSV MANIFEST [TIMING_CSV]` reads the independent declaration from disk, with optional source-index checks described above. SVG is written to stdout; read/parse/validation errors are written to stderr with failure status. CI checks identical output for equivalent inputs, rejects mismatched experiment/source/segment identities, geometry and timing, and publishes the synthetic inputs and SVG in the `synthetic-frame-annotations` artifact.

Each accepted experiment must include its source manifest, annotation table, calibration assumptions, fit configuration, residuals, held-out errors, and a reproducible command with tool versions. Publish an SVG or PNG showing observations and the fitted trajectory, plus residuals against time and an event timeline with uncertainty. Label axes and units; show missing intervals and distinguish pixels from world coordinates. Use original plots when redistributing source frames is not permitted.

The first extraction milestone is one auditable clip with timestamped annotations and a matching graphical report. A source list alone does not complete this milestone or validate the current game model.
