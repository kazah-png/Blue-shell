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
  assert ("x (m)" `contains` svg && "y (m)" `contains` svg) "trajectory axes identify position units"
  assert (not ("time / position" `contains` svg)) "spatial axes are not labelled as time"
  let at x y = initialState {statePosition = Position (Metres x) (Metres y)}
      longPlot = trajectorySvg [at 0 0, at 8750 0]
      signedPlot = trajectorySvg [at (-100) (-30), at 100 30]
      extremePlot = trajectorySvg [at (-1.0e308) 0, at 1.0e308 0]
  assert ("points=\"88.0,172.0 592.0,172.0\"" `contains` longPlot) "long trajectory endpoints remain inside the viewport"
  assert ("points=\"88.0,282.0 592.0,62.0\"" `contains` signedPlot) "negative positions fit and y increases upward"
  assert ("points=\"88.0,172.0 592.0,172.0\"" `contains` extremePlot) "finite extreme coordinates do not overflow the projection"
  assert ("No trajectory samples" `contains` trajectorySvg []) "empty trajectory is explicitly labelled"
  assert ("Cannot plot non-finite positions" `contains` trajectorySvg [at (0 / 0) 0]) "invalid positions are explicitly labelled"
  assert (not ("<polyline" `contains` trajectorySvg [at (1 / 0) 0])) "infinite coordinates do not produce invalid SVG geometry"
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
