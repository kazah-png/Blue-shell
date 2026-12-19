module Main (main) where

import BlueShell.Core
import BlueShell.Physics

main :: IO ()
main = do
  let acceleration _ = Velocity (MetresPerSecond 1) (MetresPerSecond 0)
      states = simulate 1000 (Seconds 0.01) acceleration initialState
  putStrLn "scenario,steps,final_distance_m"
  putStrLn ("constant-acceleration," ++ show (length states) ++ "," ++ show (trajectoryDistance (last states)))

