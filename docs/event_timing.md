# Durations from uncertain event windows

`BlueShell.Measure.eventDurationChecked start end` computes a duration range from two event-time windows. Both windows must refer to the same clock, unit and continuous segment. The function returns `Either String Interval`; it does not locate an event in footage or establish the validity of the supplied bounds.

For start `[sLow, sHigh]` and end `[eLow, eHigh]`, the shortest possible duration is `eLow - sHigh`, and the longest is `eHigh - sLow`. The function requires finite, ordered windows with `sHigh <= eLow`. Touching windows and coincident point events are allowed; overlapping or reversed windows are rejected rather than silently clipped to zero. Signed source timestamps are supported, and non-finite subtraction results are rejected.

## Synthetic arithmetic example

These invented windows are regression fixtures, not readings from MK64 or Double Dash. Values use exact binary fractions so this example has no decimal-rounding discrepancy.

| Start window (source seconds) | End window (source seconds) | Duration range (source seconds) |
| --- | --- | --- |
| `[1, 1.125]` | `[1.5, 1.75]` | `[0.375, 0.75]` |
| `[-2, -1.875]` | `[-1.5, -1.25]` | `[0.375, 0.75]` |
| `[1.125, 1.125]` | `[1.5, 1.5]` | `[0.375, 0.375]` |
| `[0, 2]` | `[2, 4]` | `[0, 4]` |
| `[1, 2]` | `[1.5, 3]` | Rejected: overlapping windows |

```mermaid
flowchart LR
  A["Start window<br/>1 to 1.125 source seconds"] --> C["Shortest: 1.5 - 1.125 = 0.375 s"]
  B["End window<br/>1.5 to 1.75 source seconds"] --> C
  A --> D["Longest: 1.75 - 1 = 0.75 s"]
  B --> D
  C --> E["Duration range<br/>0.375 to 0.75 source seconds"]
  D --> E
```

The diagram explains endpoint arithmetic; its layout is not a time-scaled trajectory. Run `cabal test blue-shell-measure` to reproduce the checks, including signed clock origins, point events, touching windows, invalid ordering, non-finite inputs and overflow. GitHub Actions runs this suite as part of the Haskell and quality workflows.

## Reproduce the CSV from the command line

```text
cabal run -v0 blue-shell -- event-duration 1 1.125 1.5 1.75 > duration.csv
```

The four arguments are the earliest/latest start and earliest/latest end in source presentation seconds, in that order. The output retains both input windows alongside the result:

```csv
start_low_s,start_high_s,end_low_s,end_high_s,duration_low_s,duration_high_s
1.0,1.125,1.5,1.75,0.375,0.75
```

The executable validates all inputs before emitting either CSV line. Invalid numeric text, non-finite values, reversed/overlapping windows and numeric overflow produce stderr and a nonzero exit status with no stdout. Signed origins and touching or point windows remain valid. Shell redirection can still create an empty file on failure; check the exit status before accepting an output.

After `cabal build all`, `bash tests/integration/event-duration-cli.sh` checks exact CSV results and rejection behavior. Actions publishes `synthetic-event-duration`, containing the generated CSV, this arithmetic diagram in Markdown, and a manifest with the command, synthetic clock/source declaration, repository revision and compiler/program versions. The diagram needs a Mermaid-capable Markdown viewer; [the repository page](https://github.com/kazah-png/Blue-shell/blob/main/docs/event_timing.md#synthetic-arithmetic-example) provides one. The CSV alone does not carry source identity or evidence: for actual observations, retain the supporting source/segment and event-window records described below.

## Applying windows to footage

Record an observable event definition, source/segment identity, decoded frame indices and PTS supporting each earliest/latest boundary, why the event lies within that window, and any occlusion or skipped frames. A last-negative/first-positive pair is only a bracket when the event definition and intervening continuity justify it. Two distant player screenshots or the first selected image alone do not automatically bound onset. Leave an unsupported bound unknown; do not pass an invented numeric value to this function.

Keep public-player labels, decoded source PTS, running game clocks, lap-result displays and external timers separate. Source-time duration is not game-time duration without a documented temporal mapping. Do not feed the exploratory HUD readings in the source register into this function as if they were accepted calibrated event windows. Follow the [clock and annotation protocol](video_extraction.md#distinguish-the-clocks-before-temporal-calibration).

The helper takes ordinary `Interval` values, so it cannot enforce clock identity or units. Its result uses ordinary `Double` subtraction, not outward-rounded certified bounds or a statistical confidence interval. It treats all endpoint combinations as possible; shared timing errors or other dependence may make the range wider than necessary. Nearly equal or very large input times may lose precision. Keep exact integer PTS and their rational time base in the extraction bundle and document any conversion to these floating-point windows. This arithmetic does not validate engine timing, causal mechanisms, or the nominal game parameters.
