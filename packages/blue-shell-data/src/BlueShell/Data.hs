module BlueShell.Data
  ( Experiment(..), renderExperiment, reproducibilityHeader
  , FrameObservation(..), frameObservationHeader, renderFrameObservation
  ) where

import BlueShell.Core
import Data.Char (isSpace)
import Data.List (intercalate)

data Experiment = Experiment
  { experimentId :: String
  , experimentGame :: GameId
  , experimentSeed :: Integer
  , experimentCommit :: String
  , experimentObservations :: [TrajectoryState]
  } deriving (Eq, Read, Show)

renderExperiment :: Experiment -> String
renderExperiment experiment = experimentId experiment ++ "," ++ show (experimentGame experiment) ++ "," ++ show (experimentSeed experiment) ++ "," ++ experimentCommit experiment ++ "," ++ show (length (experimentObservations experiment))

reproducibilityHeader :: String
reproducibilityHeader = "experiment_id,game,seed,git_commit,observation_count"

-- | One manually annotated visible point in decoded image coordinates.
-- Pixel coordinates are not calibrated world distances. Timestamps refer to
-- source presentation time, which may have a negative stream origin.
data FrameObservation = FrameObservation
  { frameExperimentId :: String
  , frameSourceId :: String
  , frameSegmentId :: String
  , frameIndex :: Integer
  , framePresentationTime :: Seconds
  , frameElapsedTime :: Seconds
  , frameXPixel :: Double
  , frameYPixel :: Double
  , frameUncertaintyPixel :: Double
  , frameEvent :: String
  , frameNote :: String
  } deriving (Eq, Read, Show)

-- | Column order for visible-frame annotations, independent of trajectory CSV.
frameObservationHeader :: String
frameObservationHeader = "experiment_id,source_id,segment_id,frame_index,pts_s,elapsed_s,shell_x_px,shell_y_px,uncertainty_px,visibility,event,note"

-- | Validate an annotation and encode one CSV record, without a trailing newline.
-- Segment ordering, image bounds and elapsed-time origin require manifest-level
-- checks; this function validates only an individual row.
renderFrameObservation :: FrameObservation -> Either String String
renderFrameObservation observation
  | any (all isSpace) identifiers = Left "Observation identifiers must not be blank."
  | frameIndex observation < 0 = Left "Frame index must be nonnegative."
  | any (\value -> isNaN value || isInfinite value) values = Left "Observation values must be finite."
  | any (< 0) [elapsed, x, y, uncertainty] = Left "Elapsed time, pixel coordinates and uncertainty must be nonnegative."
  | otherwise = Right (intercalate "," (map csvField fields))
  where
    identifiers = [frameExperimentId observation, frameSourceId observation, frameSegmentId observation]
    Seconds pts = framePresentationTime observation
    Seconds elapsed = frameElapsedTime observation
    x = frameXPixel observation
    y = frameYPixel observation
    uncertainty = frameUncertaintyPixel observation
    values = [pts, elapsed, x, y, uncertainty]
    fields = identifiers ++ [show (frameIndex observation)] ++ map show values
      ++ ["visible", frameEvent observation, frameNote observation]

csvField :: String -> String
csvField value
  | any (`elem` ",\"\r\n") value = '"' : concatMap escape value ++ "\""
  | otherwise = value
  where
    escape '"' = "\"\""
    escape character = [character]
