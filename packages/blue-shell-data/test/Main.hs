module Main (main) where

import BlueShell.Core
import BlueShell.Data
import BlueShell.Data.Csv (parseFrameObservations, parseFrameSegmentManifest, parseFrameTimings)
import BlueShell.Data.Timing
import Data.Either (isLeft)

main :: IO ()
main = do
  let experiment = Experiment "smoke" MK64 7 "local" [initialState]
  assert (renderExperiment experiment == "smoke,MK64,7,local,1") "experiment rendering"
  assert (reproducibilityHeader == "experiment_id,game,seed,git_commit,observation_count") "reproducibility header"
  -- Synthetic annotations exercise the boundary; these are not gameplay data.
  let observation = FrameObservation "fixture" "source" "segment" 12
        (Seconds 0.4) (Seconds 0.1) 120 80 1 "approach" "clear"
  assert (renderFrameObservation observation == Right
    "fixture,source,segment,12,0.4,0.1,120.0,80.0,1.0,visible,approach,clear") "visible frame column order and units"
  assert (renderFrameObservation (observation {frameNote = "edge, \"blurred\"\nreview"}) == Right
    "fixture,source,segment,12,0.4,0.1,120.0,80.0,1.0,visible,approach,\"edge, \"\"blurred\"\"\nreview\"") "CSV preserves commas quotes and newlines"
  assert (renderFrameObservation (observation {framePresentationTime = Seconds (-1)}) == Right
    "fixture,source,segment,12,-1.0,0.1,120.0,80.0,1.0,visible,approach,clear") "signed source timestamps are supported"
  mapM_ (\bad -> assert (isLeft (renderFrameObservation bad)) "invalid annotation is rejected")
    [ observation {frameSourceId = " \t"}
    , observation {frameSegmentId = ""}
    , observation {frameIndex = -1}
    , observation {frameElapsedTime = Seconds (-0.1)}
    , observation {frameXPixel = -1}
    , observation {frameYPixel = 0 / 0}
    , observation {framePresentationTime = Seconds (1 / 0)}
    , observation {frameUncertaintyPixel = -1}
    , observation {frameUncertaintyPixel = 1 / 0}
    ]
  let segment = FrameSegment "fixture" "source" "segment" 640 480 (Seconds 0.3)
      next = observation {frameIndex = 15, framePresentationTime = Seconds 0.5,
        frameElapsedTime = Seconds 0.2, frameXPixel = 125}
  assert (renderFrameSegmentManifest segment == Right (unlines
    [frameSegmentHeader, "fixture,source,segment,640,480,0.3"])) "manifest fields have stable order and units"
  let quotedSegment = segment {segmentSourceId = "source,\"quoted\"\nline", segmentTimeOrigin = Seconds (-2)}
  assert ((renderFrameSegmentManifest quotedSegment >>= parseFrameSegmentManifest) == Right quotedSegment)
    "manifest round trip preserves quoted identifiers and signed clock origins"
  assert (parseFrameSegmentManifest ('\xfeff' : frameSegmentHeader ++ "\r\nfixture,source,segment,640,480,0.3\r\n")
    == Right segment) "manifest accepts BOM and CRLF"
  mapM_ (\input -> assert (isLeft (parseFrameSegmentManifest input)) "invalid manifest CSV is rejected")
    [ "", frameSegmentHeader, "wrong\nfixture,source,segment,640,480,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,640,480,0.3\nfixture,source,segment,640,480,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,640,480"
    , frameSegmentHeader ++ "\nfixture,source,segment,0,480,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,640,-1,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,640.5,480,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,18446744073709552256,480,0.3"
    , frameSegmentHeader ++ "\nfixture,,segment,640,480,0.3"
    , frameSegmentHeader ++ "\nfixture,source,segment,640,480,1e999"
    ]
  assert (isLeft (renderFrameSegmentManifest (segment {segmentWidth = 0}))) "manifest encoder validates dimensions"
  assert (isLeft (renderFrameSegmentManifest (segment {segmentTimeOrigin = Seconds (0 / 0)}))) "manifest encoder validates origin"
  case renderFrameSegment segment [observation {frameNote = "edge, \"blurred\"\r\nreview"}, next] of
    Left message -> fail message
    Right csv -> assert (parseFrameObservations csv == Right
      [observation {frameNote = "edge, \"blurred\"\r\nreview"}, next]) "CSV import round trip preserves multiline annotations"
  let validRow = "fixture,source,segment,12,0.4,0.1,120,80,1,visible,approach,clear"
  assert (parseFrameObservations ('\xfeff' : frameObservationHeader ++ "\r\n" ++ validRow ++ "\r\n")
    == Right [observation]) "CSV accepts BOM and CRLF"
  assert (parseFrameObservations (frameObservationHeader ++ "\n" ++ validRow)
    == Right [observation]) "CSV accepts missing final newline"
  mapM_ (\csv -> assert (isLeft (parseFrameObservations csv)) "malformed CSV is rejected")
    [ "", frameObservationHeader, "wrong\n" ++ validRow
    , frameObservationHeader ++ "\n\"unterminated"
    , frameObservationHeader ++ "\n\"fixture\"extra,source"
    , frameObservationHeader ++ "\nfi\"xture,source"
    , frameObservationHeader ++ "\n" ++ validRow ++ ",extra"
    , frameObservationHeader ++ "\nfixture,source,segment,no,0.4,0.1,120,80,1,visible,approach,clear"
    , frameObservationHeader ++ "\nfixture,source,segment,12,0.4,0.1,120,80,-1,visible,approach,clear"
    , frameObservationHeader ++ "\nfixture,source,segment,12,0.4,0.1,120,80,1,occluded,approach,clear"
    ]
  assert (renderFrameSegment segment [observation, next] == Right (unlines
    [ frameObservationHeader
    , "fixture,source,segment,12,0.4,0.1,120.0,80.0,1.0,visible,approach,clear"
    , "fixture,source,segment,15,0.5,0.2,125.0,80.0,1.0,visible,approach,clear"
    ])) "segment accepts frame gaps and produces a complete table"
  mapM_ (\rows -> assert (isLeft (renderFrameSegment segment rows)) "invalid segment rows are rejected")
    [ []
    , [observation, observation]
    , [next, observation]
    , [observation {frameSourceId = "other"}]
    , [observation {frameXPixel = 640}]
    , [observation {frameYPixel = 480}]
    , [observation {frameElapsedTime = Seconds 0.2}]
    , [observation, next {framePresentationTime = Seconds 0.4, frameElapsedTime = Seconds 0.1}]
    ]
  mapM_ (\bad -> assert (isLeft (renderFrameSegment bad [observation])) "invalid manifest is rejected")
    [ segment {segmentWidth = 0}
    , segment {segmentHeight = -1}
    , segment {segmentSourceId = ""}
    , segment {segmentTimeOrigin = Seconds (0 / 0)}
    , segment {segmentTimeOrigin = Seconds (1 / 0)}
    ]
  timingTests

timingTests :: IO ()
timingTests = do
  let first = FrameTiming "source" 0 (-1000) (Seconds (-1)) (Seconds 0) Nothing
      second = FrameTiming "source" 1 (-900) (Seconds (-0.9)) (Seconds 0.1) (Just (Seconds 0.1))
      third = FrameTiming "source" 2 (-650) (Seconds (-0.65)) (Seconds 0.35) (Just (Seconds 0.25))
      timings = [first, second, third]
      csv = unlines [frameTimingHeader, "source,0,-1000,-1,0,", "source,1,-900,-0.9,0.1,0.1", "source,2,-650,-0.65,0.35,0.25"]
  assert (validateFrameTimings timings == Right ()) "signed variable source timing is valid"
  assert (parseFrameTimings csv == Right timings) "timing CSV preserves integer PTS and source seconds"
  assert (parseFrameTimings ('\xfeff' : frameTimingHeader ++ "\r\n\"source,one\",0,-1000,-1,0,\r\n")
    == Right [first {timingSourceId = "source,one"}]) "timing import supports BOM CRLF and quoted identifiers"
  mapM_ (\rows -> assert (isLeft (validateFrameTimings rows)) "inconsistent timing index is rejected")
    [ [], [first {timingSourceId = " "}], [first {timingFrameIndex = 1}]
    , [first {timingElapsedTime = Seconds 1}]
    , [first {timingPresentationTime = Seconds (0 / 0)}]
    , [first {timingDelta = Just (Seconds 0)}]
    , [first, second {timingFrameIndex = 0}]
    , [first, third]
    , [first, second {timingTicks = -1000}]
    , [first, second {timingTicks = -1001}]
    , [first, second {timingSourceId = "other"}]
    , [first, second {timingElapsedTime = Seconds (-0.1)}]
    , [first, second {timingPresentationTime = Seconds (-1)}]
    , [first, second {timingDelta = Nothing}]
    , [first, second {timingDelta = Just (Seconds 0.2)}]
    , [first, second {timingDelta = Just (Seconds (1 / 0))}]
    ]
  mapM_ (\input -> assert (isLeft (parseFrameTimings input)) "malformed timing CSV is rejected")
    [ "", frameTimingHeader, "wrong\nsource,0,0,0,0,"
    , frameTimingHeader ++ "\nsource,0,0,0,0"
    , frameTimingHeader ++ "\nsource,0,0.5,0,0,"
    , frameTimingHeader ++ "\nsource,0,no,0,0,"
    , frameTimingHeader ++ "\nsource,0,0,1e999,0,"
    ]
  let segment = FrameSegment "experiment" "source" "segment" 160 90 (Seconds (-0.9))
      observation = FrameObservation "experiment" "source" "segment" 1
        (Seconds (-0.9)) (Seconds 0) 10 20 1 "unknown" "Synthetic"
      later = observation {frameIndex = 2, framePresentationTime = Seconds (-0.65), frameElapsedTime = Seconds 0.25}
  assert (validateObservationTimings segment timings [observation, later] == Right ())
    "segment origin may differ from decoded source origin"
  assert (validateObservationTimings segment timings [later] == Right ()) "unannotated source frames may be skipped"
  assert (isLeft (validateObservationTimings segment [first {timingSourceId = "other"}] [observation]))
    "source mismatch is rejected"
  mapM_ (\rows -> assert (isLeft (validateObservationTimings segment timings rows)) "unmatched annotation timing is rejected")
    [ [], [observation {frameIndex = 0}], [observation {frameIndex = 3}]
    , [observation {framePresentationTime = Seconds (-0.89), frameElapsedTime = Seconds 0.01}]
    , [observation {frameXPixel = 160}]
    , [observation {frameSourceId = "other"}]
    , [later, observation]
    ]
  assert (validateObservationTimings segment timings
    [observation {framePresentationTime = Seconds (-0.8999995), frameElapsedTime = Seconds 0.0000005}] == Right ())
    "decimal comparison allows at most one microsecond of rounding"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
