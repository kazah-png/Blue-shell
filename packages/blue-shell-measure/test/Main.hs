module Main (main) where

import BlueShell.Core
import BlueShell.Measure
import Data.Either (isLeft)

main :: IO ()
main = do
  assert (intervalWidth (Interval 2 5) == 3) "interval width"
  assert (convertDistance (Interval 0.1 0.2) (Interval 10 20) == Interval 1 4) "interval conversion"
  assert (convertDistance (Interval 0.5 2) (Interval (-8) (-4)) == Interval (-16) (-2))
    "negative displacement must not reverse or shrink the converted range"
  assert (convertDistance (Interval 0.5 2) (Interval (-4) 6) == Interval (-8) 12)
    "a displacement crossing zero needs both extreme products"
  assert (convertDistance (Interval (-3) (-2)) (Interval (-4) (-1)) == Interval 2 12)
    "legacy multiplication handles two negative intervals"
  assert (convertDistance (Interval (-2) 3) (Interval (-4) 5) == Interval (-12) 15)
    "legacy multiplication handles mixed signs in both intervals"
  assert (convertDistanceChecked (Interval 0.5 2) (Interval (-8) (-4)) == Right (Interval (-16) (-2)))
    "checked conversion preserves signed displacements"
  assert (convertDistanceChecked (Interval 0.5 2) (Interval 4 8) == Right (Interval 2 16))
    "checked conversion preserves positive distances"
  assert (convertDistanceChecked (Interval 0.5 2) (Interval (-4) 6) == Right (Interval (-8) 12))
    "checked conversion accepts displacement uncertainty across zero"
  assert (convertDistanceChecked (Interval 2 2) (Interval (-3) (-3)) == Right (Interval (-6) (-6)))
    "point intervals are valid"
  assert (convertDistanceChecked (Interval 0.5 2) (Interval 0 0) == Right (Interval 0 0))
    "exactly zero displacement remains valid"
  mapM_ (\(scale, displacement) -> assert (isLeft (convertDistanceChecked scale displacement))
      "invalid or unrepresentable physical conversion is rejected")
    [ (Interval 2 1, Interval 1 2)
    , (Interval 1 2, Interval 2 1)
    , (Interval 0 1, Interval 1 2)
    , (Interval (-1) 2, Interval 1 2)
    , (Interval (0 / 0) 2, Interval 1 2)
    , (Interval 1 (1 / 0), Interval 1 2)
    , (Interval 1 2, Interval (-1 / 0) 2)
    , (Interval 1 2, Interval 1 (0 / 0))
    , (Interval 1e308 1e308, Interval 2 3)
    , (Interval 1e-300 1e-300, Interval 1e-300 2e-300)
    ]
  assert (relativeScale (mechanicsFor MK64) (mechanicsFor Eight) > 1) "cross-game scale"
  eventTimingTests

eventTimingTests :: IO ()
eventTimingTests = do
  -- Exact binary fractions isolate window arithmetic from decimal rounding.
  assert (eventDurationChecked (Interval 1 1.125) (Interval 1.5 1.75)
    == Right (Interval 0.375 0.75)) "uncertain endpoints give shortest and longest possible duration"
  assert (eventDurationChecked (Interval (-2) (-1.875)) (Interval (-1.5) (-1.25))
    == Right (Interval 0.375 0.75)) "changing source origin preserves duration with signed timestamps"
  assert (eventDurationChecked (Interval 1.125 1.125) (Interval 1.5 1.5)
    == Right (Interval 0.375 0.375)) "exact event times give a point duration"
  assert (eventDurationChecked (Interval 0 2) (Interval 2 4)
    == Right (Interval 0 4)) "touching windows permit zero duration"
  assert (eventDurationChecked (Interval 2 2) (Interval 2 2)
    == Right (Interval 0 0)) "coincident exact timestamps are valid"
  mapM_ (\(start, end) -> assert (isLeft (eventDurationChecked start end))
      "ambiguous or invalid event windows must not produce an accepted duration")
    [ (Interval 1 2, Interval 1.5 3)
    , (Interval 3 4, Interval 1 2)
    , (Interval 2 1, Interval 3 4)
    , (Interval 0 1, Interval 4 3)
    , (Interval (0 / 0) 1, Interval 2 3)
    , (Interval 0 1, Interval 2 (0 / 0))
    , (Interval (-1 / 0) 0, Interval 1 2)
    , (Interval 0 1, Interval 2 (1 / 0))
    , (Interval (-1e308) (-1e308), Interval 1e308 1e308)
    ]

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

