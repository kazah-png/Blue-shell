module Main (main) where

import BlueShell.Conjecture
import BlueShell.Core
import BlueShell.Data (FrameObservation(..), FrameSegment(..))
import BlueShell.Data.Csv (parseFrameObservations, parseFrameSegmentManifest, parseFrameTimings)
import BlueShell.Data.Timing (validateObservationTimings)
import BlueShell.Physics
import BlueShell.Viz
import Control.Exception (evaluate)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO (hPutStrLn, stderr)
import System.IO.Error (tryIOError)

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
    ["export"] -> putStr (trajectoryCsv nominalTrajectory)
    ["plot"] -> putStr (trajectorySvg nominalTrajectory)
    ["plot-frames", path, manifestPath] -> plotFramesWithManifest path manifestPath
    ["plot-frames", path, manifestPath, timingPath] -> plotFramesWithTiming path manifestPath timingPath
    ["plot-frames", path, widthText, heightText, originText] ->
      case (readMaybe widthText, readMaybe heightText, readMaybe originText) of
        (Just width, Just height, Just origin) -> plotFrames path width height origin
        _ -> usageError
    ["help"] -> usage
    _ -> usageError

-- Both artifacts describe the same five-second nominal model experiment.
nominalTrajectory :: [TrajectoryState]
nominalTrajectory = simulate 50 (Seconds 0.1) (gameAcceleration MK64) initialState

plotFrames :: FilePath -> Int -> Int -> Double -> IO ()
plotFrames path width height origin = do
  contents <- readInputFile path
  case contents of
    Left message -> commandError message
    Right input -> case parseFrameObservations input of
      Left message -> commandError message
      Right [] -> commandError "No visible observations to plot."
      Right observations@(firstObservation : _) -> do
        let segment = FrameSegment (frameExperimentId firstObservation)
              (frameSourceId firstObservation) (frameSegmentId firstObservation)
              width height (Seconds origin)
        case frameObservationSvg segment observations of
          Left message -> commandError message
          Right svg -> putStr svg

plotFramesWithManifest :: FilePath -> FilePath -> IO ()
plotFramesWithManifest path manifestPath = do
  manifestInput <- readInputFile manifestPath
  case manifestInput >>= parseFrameSegmentManifest of
    Left message -> commandError message
    Right segment -> do
      observationsInput <- readInputFile path
      case observationsInput >>= parseFrameObservations >>= frameObservationSvg segment of
        Left message -> commandError message
        Right svg -> putStr svg

plotFramesWithTiming :: FilePath -> FilePath -> FilePath -> IO ()
plotFramesWithTiming path manifestPath timingPath = do
  observationsInput <- readInputFile path
  manifestInput <- readInputFile manifestPath
  timingInput <- readInputFile timingPath
  let result = do
        observations <- observationsInput >>= parseFrameObservations
        segment <- manifestInput >>= parseFrameSegmentManifest
        timings <- timingInput >>= parseFrameTimings
        validateObservationTimings segment timings observations
        frameObservationSvg segment observations
  case result of
    Left message -> commandError message
    Right svg -> putStr svg

readInputFile :: FilePath -> IO (Either String String)
readInputFile path = do
  result <- tryIOError $ do
    input <- readFile path
    _ <- evaluate (length input)
    pure input
  pure (either (Left . ("Cannot read CSV input: " ++) . show) Right result)

runSimulation :: GameId -> Int -> Double -> IO ()
runSimulation game seconds step = do
  let states = simulate (max 0 (round (fromIntegral seconds / step))) (Seconds step) (gameAcceleration game) initialState
  putStrLn ("game=" ++ show game ++ ",model=" ++ mechanicsFlightModel (mechanicsFor game))
  putStrLn ("samples=" ++ show (length states) ++ ",distance_m=" ++ show (trajectoryDistance (last states)))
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
usage = putStrLn usageText

usageText :: String
usageText = "blue-shell {simulate [GAME SECONDS STEP]|validate|conjecture|export|plot|plot-frames CSV MANIFEST [TIMING_CSV]|plot-frames CSV WIDTH HEIGHT ORIGIN_SECONDS|version|help}"

usageError :: IO ()
usageError = commandError usageText

commandError :: String -> IO ()
commandError message = hPutStrLn stderr message >> exitFailure

