module Main (main) where

import BlueShell.Conjecture
import BlueShell.Core
import BlueShell.Physics
import BlueShell.Viz
import System.Environment (getArgs)

main :: IO ()
main = do
  arguments <- getArgs
  case arguments of
    ["version"] -> putStrLn "blue-shell 0.1.0.0"
    ["validate"] -> putStrLn (if length allGames == 7 then "valid" else "invalid")
    ["conjecture"] -> print (evaluateSpeedHypothesis MK64 30)
    ["simulate"] -> runSimulation MK64 50 0.1
    ["simulate", gameText, secondsText, stepText] -> case (parseGame gameText, readMaybe secondsText, readMaybe stepText) of
      (Just game, Just seconds, Just step) -> runSimulation game seconds step
      _ -> usageError
    ["export"] -> putStrLn (trajectoryCsv (take 2 (simulate 1 (Seconds 0.1) acceleration initialState)))
    ["help"] -> usage
    _ -> usageError
  where
    acceleration _ = Velocity (MetresPerSecond 1) (MetresPerSecond 0)

runSimulation :: GameId -> Int -> Double -> IO ()
runSimulation game seconds step = do
  let states = simulate (max 0 (round (fromIntegral seconds / step))) (Seconds step) acceleration initialState
  putStrLn ("game=" ++ show game ++ ",model=" ++ mechanicsFlightModel (mechanicsFor game))
  putStrLn ("samples=" ++ show (length states) ++ ",distance_m=" ++ show (trajectoryDistance (last states)))
  where
    acceleration _ = Velocity (MetresPerSecond 1) (MetresPerSecond 0)

parseGame :: String -> Maybe GameId
parseGame text = case text of
  "MK64" -> Just MK64
  "DoubleDash" -> Just DoubleDash
  "DS" -> Just DS
  "Wii" -> Just Wii
  "7" -> Just Seven
  "8" -> Just Eight
  "World" -> Just World
  _ -> Nothing

readMaybe :: Read a => String -> Maybe a
readMaybe text = case reads text of
  [(value, "")] -> Just value
  _ -> Nothing

usage :: IO ()
usage = putStrLn "blue-shell {simulate [GAME SECONDS STEP]|validate|conjecture|export|version|help}"

usageError :: IO ()
usageError = usage

