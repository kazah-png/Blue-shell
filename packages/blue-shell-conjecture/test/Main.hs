module Main (main) where

import BlueShell.Conjecture
import BlueShell.Core (GameId(MK64))

main :: IO ()
main = do
  assert (conjectureStatus (evaluateSpeedHypothesis MK64 30) == Supported) "supported conjecture"
  assert (conjectureStatus (evaluateSpeedHypothesis MK64 100) == Inconclusive) "inconclusive conjecture"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
