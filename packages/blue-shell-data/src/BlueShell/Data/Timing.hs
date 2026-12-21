module BlueShell.Data.Timing
  ( FrameTiming(..), frameTimingHeader, validateFrameTimings, validateObservationTimings
  ) where

import BlueShell.Core (Seconds(..))
import BlueShell.Data
  ( FrameObservation(..), FrameSegment(..), renderFrameSegment )
import Data.Char (isSpace)

-- | One row from probe-video.py, with source rather than game time.
-- The original manifest remains necessary for the rational time base and hash.
data FrameTiming = FrameTiming
  { timingSourceId :: String
  , timingFrameIndex :: Integer
  , timingTicks :: Integer
  , timingPresentationTime :: Seconds
  , timingElapsedTime :: Seconds
  , timingDelta :: Maybe Seconds
  } deriving (Eq, Read, Show)

frameTimingHeader :: String
frameTimingHeader = "source_id,frame_index,pts,pts_s,elapsed_s,delta_pts_s"

-- | Require a complete, ordered index from decoded frame zero. Decimal time
-- consistency uses the same one-microsecond tolerance as annotation segments.
validateFrameTimings :: [FrameTiming] -> Either String ()
validateFrameTimings [] = Left "Timing index contains no frames."
validateFrameTimings rows@(first : rest)
  | all isSpace (timingSourceId first) = Left "Timing source identifier must not be blank."
  | timingDelta first /= Nothing = Left "The first timing delta must be blank."
  | not (and (zipWith validRow [0..] rows)) = Left "Timing rows must have one source, consecutive indices and consistent finite times."
  | not (and (zipWith validInterval rows rest)) = Left "Timing ticks and seconds must increase, with matching positive deltas."
  | otherwise = Right ()
  where
    Seconds origin = timingPresentationTime first
    validRow index row = timingSourceId row == timingSourceId first
      && timingFrameIndex row == index
      && all finite [pts, elapsed]
      && elapsed >= 0 && close elapsed (pts - origin)
      where
        Seconds pts = timingPresentationTime row
        Seconds elapsed = timingElapsedTime row
    validInterval before after = timingTicks before < timingTicks after
      && previous < current && case timingDelta after of
        Just (Seconds delta) -> finite delta && delta > 0 && close delta (current - previous)
        Nothing -> False
      where
        Seconds previous = timingPresentationTime before
        Seconds current = timingPresentationTime after

finite :: Double -> Bool
finite value = not (isNaN value || isInfinite value)

close :: Double -> Double -> Bool
close left right = abs (left - right) <= 1e-6

-- | Cross-check annotations against their declared segment and a complete source
-- index. The segment may start later than the source. Gaps in annotations are
-- allowed; their source frame indices and presentation seconds must still match.
-- This does not verify the source hash, inspect images or calibrate game time.
validateObservationTimings :: FrameSegment -> [FrameTiming] -> [FrameObservation] -> Either String ()
validateObservationTimings segment timings observations = do
  _ <- renderFrameSegment segment observations
  validateFrameTimings timings
  case timings of
    first : _ | timingSourceId first == segmentSourceId segment -> match timings observations
    _ -> Left "Timing source differs from the segment manifest."
  where
    match _ [] = Right ()
    match [] (_ : _) = Left "Annotated frame is absent from the source timing index."
    match (row : remaining) pending@(observation : following)
      | timingFrameIndex row < frameIndex observation = match remaining pending
      | timingFrameIndex row /= frameIndex observation = Left "Annotated frame is absent from the source timing index."
      | not (close observed indexed) = Left ("Annotation PTS differs from source frame " ++ show (frameIndex observation) ++ ".")
      | otherwise = match remaining following
      where
        Seconds observed = framePresentationTime observation
        Seconds indexed = timingPresentationTime row
