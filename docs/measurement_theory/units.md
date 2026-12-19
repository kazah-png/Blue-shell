# Measurement theory

Public Haskell boundaries use named SI newtypes such as `Metres`, `Seconds`, `MetresPerSecond`, `Kilograms`, and `Joules`. This is a lightweight first boundary. The interval module carries lower and upper values for calibration uncertainty; it does not claim correlated uncertainty or a probability distribution.

The next measurement milestone is a frame-rate-aware calibration record that maps source distance units to metres with explicit confidence bounds.
