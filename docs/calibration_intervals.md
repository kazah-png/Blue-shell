# Scale intervals and signed displacement

After establishing an appropriate spatial calibration, use `BlueShell.Measure.convertDistanceChecked` to multiply a strictly positive scale interval by a signed displacement interval. Negative displacement is useful for movement left/up or relative to a chosen reference; it is not a negative travelled distance. The function returns `Either String Interval` so invalid input cannot silently become an accepted result.

For scale `[sLow, sHigh]` and displacement `[dLow, dHigh]`, take the minimum and maximum of all four endpoint products. Pairing only the two lower endpoints and the two upper endpoints is wrong when displacements are negative. The older `convertDistance` now also uses all four products, preserving its existing return type, but remains unchecked.

The following exact examples are synthetic arithmetic checks, not measurements or scale estimates for any Mario Kart game:

| Assumed scale (metres/unit) | Displacement (units) | Converted range (metres) |
| --- | --- | --- |
| `[0.5, 2]` | `[4, 8]` | `[2, 16]` |
| `[0.5, 2]` | `[-8, -4]` | `[-16, -2]` |
| `[0.5, 2]` | `[-4, 6]` | `[-8, 12]` |

```mermaid
flowchart LR
  A["Scale: 0.5 to 2 m/unit"] --> C["Four corner products"]
  B["Displacement: -8 to -4 units"] --> C
  C --> D["0.5 x -8 = -4 m"]
  C --> E["0.5 x -4 = -2 m"]
  C --> F["2 x -8 = -16 m"]
  C --> G["2 x -4 = -8 m"]
  D --> H["Minimum -16 m / maximum -2 m"]
  E --> H
  F --> H
  G --> H
```

This diagram explains the arithmetic; its layout is not a spatial trajectory. Regression tests cover the negative and zero-crossing examples, two negative intervals in the legacy function, exact zero/point intervals, reversed bounds, nonpositive calibration, non-finite inputs, overflow and nonzero products that underflow to zero.

Both input intervals must have finite, ordered endpoints. The checked function additionally requires a strictly positive lower scale bound and rejects non-finite products or nonzero endpoint products rounded to zero. A signed displacement may include zero. Computation uses ordinary `Double` multiplication: these are approximate numerical ranges, not certified outward-rounded enclosures, probability distributions, or statistical confidence intervals. Nonzero subnormal results can still have limited precision. Dependence between scale and displacement is not modelled; using all endpoint combinations can widen the range.

Do not use a metres-per-pixel interval as a substitute for camera calibration. Perspective, moving cameras, crop transforms and airborne motion require their own documented treatment. This helper applies only when a scalar scale model is justified over the selected segment. It does not derive that scale, transform the video clock, or establish that a source was measured. Preserve the source/segment identity, calibration method and uncertainty assumptions alongside any converted values, following the [video protocol](video_extraction.md#calibration-and-fitting).
