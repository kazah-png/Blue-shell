module Main (main) where

import BlueShell.Core

main :: IO ()
main = do
  assert (length allGames == 7) "registry contains seven games"
  assert (mechanicsGame (mechanicsFor MK64) == MK64) "registry lookup preserves identity"
  assert (parameterProvenance (mechanicsSpeed (mechanicsFor MK64)) == FittedParameter) "parameters retain provenance"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

