module Main (main) where

import BlueShell.Core
import BlueShell.Data
import BlueShell.Viz
import Data.Either (isLeft)

main :: IO ()
main = do
  let svg = trajectorySvg [initialState]
  assert ("<svg" `prefixOf` svg) "trajectory SVG has root element"
  assert ("<polyline" `contains` svg) "trajectory SVG has plotted path"
  -- Synthetic pixel annotations, not an extracted gameplay experiment.
  let segment = FrameSegment "fixture" "source<&>" "segment" 640 480 (Seconds 1)
      firstPoint = FrameObservation "fixture" "source<&>" "segment" 0
        (Seconds 1) (Seconds 0) 100 200 3 "approach" ""
      laterPoint = firstPoint {frameIndex = 5, framePresentationTime = Seconds 1.2,
        frameElapsedTime = Seconds 0.2, frameXPixel = 110}
  case frameObservationSvg segment [firstPoint, laterPoint] of
    Left message -> fail message
    Right figure -> do
      assert ("viewBox=\"0 0 640 480\"" `contains` figure) "pixel viewport preserves capture dimensions"
      assert ("cx=\"100.0\" cy=\"200.0\" r=\"3.0\"" `contains` figure) "coordinate uncertainty uses native pixels"
      assert ("source&lt;&amp;&gt;" `contains` figure) "source labels are XML escaped"
      assert (not ("<polyline" `contains` figure)) "frame gaps are not interpolated"
      assert ("clip-path=\"url(#capture)\"" `contains` figure) "uncertainty rings respect image bounds"
  assert (isLeft (frameObservationSvg segment [])) "empty annotation plot is rejected"
  assert (isLeft (frameObservationSvg segment [firstPoint {frameXPixel = 640}])) "out-of-frame plot is rejected"
  assert (isLeft (frameObservationSvg segment [firstPoint {frameUncertaintyPixel = 0 / 0}])) "non-finite uncertainty is rejected"
  assert (isLeft (frameObservationSvg segment [laterPoint, firstPoint])) "unordered plot is rejected"

prefixOf :: String -> String -> Bool
prefixOf prefix value = take (length prefix) value == prefix

contains :: String -> String -> Bool
contains needle value = any (prefixOf needle) (tails value)

tails :: [a] -> [[a]]
tails [] = [[]]
tails value@(_ : rest) = value : tails rest

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
