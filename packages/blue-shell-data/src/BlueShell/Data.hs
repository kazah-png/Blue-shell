module BlueShell.Data
  ( Experiment(..), renderExperiment, reproducibilityHeader
  , FrameObservation(..), frameObservationHeader, renderFrameObservation
  , FrameSegment(..), frameSegmentHeader, renderFrameSegmentManifest, renderFrameSegment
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

-- | Capture geometry and clock origin for one continuous annotation segment.
data FrameSegment = FrameSegment
  { segmentExperimentId :: String
  , segmentSourceId :: String
  , segmentId :: String
  , segmentWidth :: Int
  , segmentHeight :: Int
  , segmentTimeOrigin :: Seconds
  } deriving (Eq, Read, Show)

-- | Persist capture geometry and the source clock origin independently of rows.
frameSegmentHeader :: String
frameSegmentHeader = "experiment_id,source_id,segment_id,width_px,height_px,origin_s"

renderFrameSegmentManifest :: FrameSegment -> Either String String
renderFrameSegmentManifest segment = do
  validateFrameSegment segment
  pure (unlines [frameSegmentHeader, intercalate "," (map csvField
    [ segmentExperimentId segment, segmentSourceId segment, segmentId segment
    , show (segmentWidth segment), show (segmentHeight segment), show origin ])])
  where
    Seconds origin = segmentTimeOrigin segment

validateFrameSegment :: FrameSegment -> Either String ()
validateFrameSegment segment
  | any (all isSpace) identifiers = Left "Segment identifiers must not be blank."
  | segmentWidth segment <= 0 || segmentHeight segment <= 0 = Left "Image dimensions must be positive."
  | isNaN origin || isInfinite origin = Left "Segment time origin must be finite."
  | otherwise = Right ()
  where
    identifiers = [segmentExperimentId segment, segmentSourceId segment, segmentId segment]
    Seconds origin = segmentTimeOrigin segment

-- | Validate an ordered, nonempty segment and render a complete CSV document.
-- Frame indices and presentation times must increase strictly; gaps are allowed.
-- Elapsed time must match source time minus origin within one microsecond.
-- This does not establish capture rate, camera calibration or source authenticity.
renderFrameSegment :: FrameSegment -> [FrameObservation] -> Either String String
renderFrameSegment segment observations
  | null observations = Left "A segment must contain visible observations."
  | otherwise = do
      validateFrameSegment segment
      rows <- traverse renderFrameObservation observations
      if not (all matchesSegment observations)
        then Left "Observation identifiers differ from the segment manifest."
        else if not (all withinImage observations)
          then Left "Observation lies outside the decoded image."
          else if not (all consistentTime observations)
            then Left "Elapsed time differs from the segment clock origin."
            else if not (and (zipWith increasing observations (drop 1 observations)))
              then Left "Frame indices and source times must increase strictly."
              else Right (unlines (frameObservationHeader : rows))
  where
    identifiers = [segmentExperimentId segment, segmentSourceId segment, segmentId segment]
    Seconds origin = segmentTimeOrigin segment
    matchesSegment observation =
      [frameExperimentId observation, frameSourceId observation, frameSegmentId observation] == identifiers
    withinImage observation = frameXPixel observation < fromIntegral (segmentWidth segment)
      && frameYPixel observation < fromIntegral (segmentHeight segment)
    consistentTime observation = abs (elapsed - (pts - origin)) <= 1e-6
      where
        Seconds pts = framePresentationTime observation
        Seconds elapsed = frameElapsedTime observation
    increasing before after = frameIndex before < frameIndex after
      && framePresentationTime before < framePresentationTime after

