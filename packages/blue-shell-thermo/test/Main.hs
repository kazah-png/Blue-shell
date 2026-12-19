module Main (main) where

import BlueShell.Core
import BlueShell.Thermo

main :: IO ()
main = do
  let input = ThermalInputs (Kilograms 1) (MetresPerSecond 40) 0.1 (Kelvin 400) (Kelvin 300) 5 0.8 (Seconds 2)
      ledger = energyLedger input
  assert (kineticImpact ledger == Joules 800) "kinetic energy is dimensionally explicit"
  assert (entropyProduction ledger > 0) "positive heat loss produces entropy"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

