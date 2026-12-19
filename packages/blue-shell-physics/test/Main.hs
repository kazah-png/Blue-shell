module Main (main) where

import BlueShell.Core
import BlueShell.Physics

main :: IO ()
main = do
  let acceleration _ = Velocity (MetresPerSecond 1) (MetresPerSecond 0)
      result = rk4Step (Seconds 1) acceleration initialState
  assert (trajectoryDistance result > 0) "integrator advances position"
  assert (length (simulate 10 (Seconds 0.1) acceleration initialState) == 11) "simulation emits initial state"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

