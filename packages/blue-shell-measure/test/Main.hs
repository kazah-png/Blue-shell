module Main (main) where

import BlueShell.Core
import BlueShell.Measure

main :: IO ()
main = do
  assert (intervalWidth (Interval 2 5) == 3) "interval width"
  assert (convertDistance (Interval 0.1 0.2) (Interval 10 20) == Interval 1 4) "interval conversion"
  assert (relativeScale (mechanicsFor MK64) (mechanicsFor Eight) > 1) "cross-game scale"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

