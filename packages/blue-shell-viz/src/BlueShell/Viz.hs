module BlueShell.Viz (trajectoryCsv, svgPolyline, trajectorySvg, frameObservationSvg) where

import BlueShell.Core
import BlueShell.Data
  ( FrameObservation(..), FrameSegment(..), renderFrameSegment )

trajectoryCsv :: [TrajectoryState] -> String
trajectoryCsv states = unlines ("time_s,x_m,y_m" : map row states)
  where
    row state = showTime state ++ "," ++ showPosition state
    showTime state = let Seconds value = stateTime state in show value
    showPosition state = let Position (Metres x) (Metres y) = statePosition state in show x ++ "," ++ show y

svgPolyline :: [TrajectoryState] -> String
svgPolyline states = "<polyline fill=\"none\" stroke=\"#1565c0\" points=\"" ++ points states ++ "\"/>"
  where
    points = unwords . map point
    point state = let Position (Metres x) (Metres y) = statePosition state in show x ++ "," ++ show y

trajectorySvg :: [TrajectoryState] -> String
trajectorySvg states = unlines
  [ "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 640 360\" role=\"img\" aria-label=\"Trajectory experiment\">"
  , "<rect width=\"640\" height=\"360\" fill=\"#071a36\"/>"
  , "<path d=\"M40 320H610M40 320V20\" stroke=\"#9bdcff\" stroke-width=\"2\"/>"
  , "<g transform=\"translate(40 320) scale(10 -10)\">"
  , svgPolyline states
  , "</g>"
  , "<text x=\"48\" y=\"344\" fill=\"#d7f2ff\" font-family=\"sans-serif\" font-size=\"14\">time / position baseline</text>"
  , "</svg>"
  ]

-- | Plot validated visible annotations in their original pixel coordinate system.
-- Uncertainty circles are clipped to the capture bounds. No connecting line is
-- drawn across missing frames, and no conversion to world distances is implied.
frameObservationSvg :: FrameSegment -> [FrameObservation] -> Either String String
frameObservationSvg segment observations = do
  _ <- renderFrameSegment segment observations
  pure (unlines
    [ "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 " ++ show width ++ " " ++ show height ++ "\" role=\"img\" aria-labelledby=\"title desc\">"
    , "<title id=\"title\">" ++ xmlText (segmentSourceId segment ++ " / " ++ segmentId segment) ++ "</title>"
    , "<desc id=\"desc\">Visible frame annotations in pixels; origin top-left, x right, y down. Rings show supplied coordinate uncertainty, clipped at image bounds. Missing frames are not interpolated.</desc>"
    , "<defs><clipPath id=\"capture\"><rect width=\"" ++ show width ++ "\" height=\"" ++ show height ++ "\"/></clipPath></defs>"
    , "<rect width=\"" ++ show width ++ "\" height=\"" ++ show height ++ "\" fill=\"#071a36\"/>"
    , "<g clip-path=\"url(#capture)\">"
    , concatMap point observations
    , "</g>"
    , "<text x=\"" ++ show padding ++ "\" y=\"" ++ show (2 * padding) ++ "\" fill=\"#d7f2ff\" font-family=\"sans-serif\" font-size=\"" ++ show fontSize ++ "\">x right / y down (pixels)</text>"
    , "</svg>"
    ])
  where
    width = segmentWidth segment
    height = segmentHeight segment
    shortSide = fromIntegral (min width height) :: Double
    markerRadius = shortSide / 150
    padding = shortSide / 40
    fontSize = shortSide / 30
    point observation =
      "<g><title>" ++ xmlText ("frame " ++ show (frameIndex observation)
        ++ "; elapsed " ++ show elapsed ++ " s; uncertainty "
        ++ show (frameUncertaintyPixel observation) ++ " px") ++ "</title>"
      ++ circle (frameUncertaintyPixel observation) "fill=\"none\" stroke=\"#8dd8ff\" stroke-width=\"1\""
      ++ circle markerRadius "fill=\"#ffcf5c\"" ++ "</g>\n"
      where
        Seconds elapsed = frameElapsedTime observation
        circle radius style = "<circle cx=\"" ++ show (frameXPixel observation)
          ++ "\" cy=\"" ++ show (frameYPixel observation) ++ "\" r=\"" ++ show radius
          ++ "\" " ++ style ++ "/>"

xmlText :: String -> String
xmlText = concatMap escape
  where
    escape '&' = "&amp;"
    escape '<' = "&lt;"
    escape '>' = "&gt;"
    escape '"' = "&quot;"
    escape '\'' = "&apos;"
    escape character = [character]
