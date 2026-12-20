module Main (main) where

import BlueShell.Core
import BlueShell.Data
import BlueShell.Data.Csv (parseFrameObservations, parseFrameSegmentManifest)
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

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
