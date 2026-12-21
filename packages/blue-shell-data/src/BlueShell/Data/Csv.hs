module BlueShell.Data.Csv (parseFrameObservations, parseFrameSegmentManifest, parseFrameTimings) where

import BlueShell.Core (Seconds(..))
import BlueShell.Data
  ( FrameObservation(..), frameObservationHeader, renderFrameObservation
  , FrameSegment(..), frameSegmentHeader, renderFrameSegmentManifest )
import Text.Read (readMaybe)
import BlueShell.Data.Timing (FrameTiming(..), frameTimingHeader, validateFrameTimings)

-- | Import the complete decimal timestamp table produced by probe-video.py.
parseFrameTimings :: String -> Either String [FrameTiming]
parseFrameTimings input = do
  records <- csvRecords (dropBom input)
  expected <- csvRecords frameTimingHeader
  case (records, expected) of
    (header : rows, [required]) | header == required -> do
      timings <- traverse parseTimingRow rows
      validateFrameTimings timings
      pure timings
    _ -> Left "Unexpected source timing CSV header."

parseTimingRow :: [String] -> Either String FrameTiming
parseTimingRow [source, indexText, ticksText, ptsText, elapsedText, deltaText] = do
  index <- number "frame_index" indexText
  ticks <- number "pts" ticksText
  pts <- number "pts_s" ptsText
  elapsed <- number "elapsed_s" elapsedText
  delta <- if null deltaText then Right Nothing else Just . Seconds <$> number "delta_pts_s" deltaText
  pure (FrameTiming source index ticks (Seconds pts) (Seconds elapsed) delta)
parseTimingRow _ = Left "Each timing row must contain exactly six fields."

-- | Parse the visible-frame CSV format, preserving quoted multiline notes.
-- This validates individual rows. Apply renderFrameSegment afterwards to check
-- capture bounds, identity, ordering and the segment clock origin.
parseFrameObservations :: String -> Either String [FrameObservation]
parseFrameObservations input = do
  records <- csvRecords (dropBom input)
  expected <- csvRecords frameObservationHeader
  case (records, expected) of
    (header : rows, [required])
      | header == required && not (null rows) -> traverse parseRow rows
      | header /= required -> Left "Unexpected frame observation CSV header."
      | otherwise -> Left "Frame observation CSV contains no observations."
    _ -> Left "Frame observation CSV requires a header and observations."

-- | Read exactly one independently declared capture segment from its CSV file.
-- This does not inspect the source video or establish spatial calibration.
parseFrameSegmentManifest :: String -> Either String FrameSegment
parseFrameSegmentManifest input = do
  records <- csvRecords (dropBom input)
  expected <- csvRecords frameSegmentHeader
  case (records, expected) of
    ([header, [experiment, source, segment, widthText, heightText, originText]], [required])
      | header == required -> do
          width <- dimension "width_px" widthText
          height <- dimension "height_px" heightText
          origin <- number "origin_s" originText
          let manifest = FrameSegment experiment source segment width height (Seconds origin)
          _ <- renderFrameSegmentManifest manifest
          pure manifest
    _ -> Left "Segment manifest requires the exact header and one six-field record."

dropBom :: String -> String
dropBom ('\xfeff' : rest) = rest
dropBom value = value

dimension :: String -> String -> Either String Int
dimension field text = do
  value <- number field text :: Either String Integer
  if value <= 0 || value > toInteger (maxBound :: Int)
    then Left ("Image dimension is outside the supported positive integer range: " ++ field)
    else Right (fromInteger value)

parseRow :: [String] -> Either String FrameObservation
parseRow fields = case fields of
  [experiment, source, segment, indexText, ptsText, elapsedText, xText, yText, uncertaintyText, visibility, event, note]
    | visibility /= "visible" -> Left "Only visible frame observations are supported."
    | otherwise -> do
        index <- number "frame_index" indexText
        pts <- number "pts_s" ptsText
        elapsed <- number "elapsed_s" elapsedText
        x <- number "shell_x_px" xText
        y <- number "shell_y_px" yText
        uncertainty <- number "uncertainty_px" uncertaintyText
        let observation = FrameObservation experiment source segment index
              (Seconds pts) (Seconds elapsed) x y uncertainty event note
        _ <- renderFrameObservation observation
        pure observation
  _ -> Left "Each frame observation must contain exactly twelve fields."

number :: Read a => String -> String -> Either String a
number field value = case readMaybe value of
  Just parsed -> Right parsed
  Nothing -> Left ("Invalid numeric field: " ++ field)

data CsvMode = FieldStart | Unquoted | Quoted | AfterQuote deriving (Eq)

csvRecords :: String -> Either String [[String]]
csvRecords = go FieldStart [] [] []
  where
    go Quoted _ _ _ [] = Left "Unterminated quoted CSV field."
    go mode field fields rows []
      | mode == FieldStart && null field && null fields = Right (reverse rows)
      | otherwise = Right (reverse (reverse (reverse field : fields) : rows))
    go Quoted field fields rows ('"' : '"' : rest) = go Quoted ('"' : field) fields rows rest
    go Quoted field fields rows ('"' : rest) = go AfterQuote field fields rows rest
    go Quoted field fields rows (character : rest) = go Quoted (character : field) fields rows rest
    go _ field fields rows (',' : rest) = go FieldStart [] (reverse field : fields) rows rest
    go _ field fields rows ('\r' : '\n' : rest) = endRecord field fields rows rest
    go _ field fields rows ('\n' : rest) = endRecord field fields rows rest
    go _ _ _ _ ('\r' : _) = Left "Bare carriage return outside a quoted CSV field."
    go FieldStart field fields rows ('"' : rest) = go Quoted field fields rows rest
    go _ _ _ _ ('"' : _) = Left "Unexpected quote in CSV field."
    go AfterQuote _ _ _ _ = Left "Unexpected text after a quoted CSV field."
    go _ field fields rows (character : rest) = go Unquoted (character : field) fields rows rest
    endRecord field fields rows = go FieldStart [] [] (reverse (reverse field : fields) : rows)
