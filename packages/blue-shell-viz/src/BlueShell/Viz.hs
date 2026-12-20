module BlueShell.Viz (trajectoryCsv, svgPolyline, trajectorySvg, frameObservationSvg) where

import BlueShell.Core
import BlueShell.Data
  ( FrameObservation(..), FrameSegment(..), renderFrameSegment )
import Numeric (showGFloat)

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
trajectorySvg states = unlines $
  [ "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 640 360\" role=\"img\" aria-labelledby=\"title desc\">"
  , "<title id=\"title\">Simulated trajectory</title>"
  , "<desc id=\"desc\">Model positions in metres, not video measurements. Axes scale independently to fit all samples; geometric angles are not preserved. Start is gold; end is pink.</desc>"
  , "<rect width=\"640\" height=\"360\" fill=\"#071a36\"/>"
  , label 320 24 "middle" "Simulated trajectory (model only)"
  ] ++ contents ++ ["</svg>"]
  where
    positions = [(x, y) | state <- states,
      let Position (Metres x) (Metres y) = statePosition state]
    finite value = not (isNaN value || isInfinite value)
    valid = all (\(x, y) -> finite x && finite y) positions
    contents
      | null positions = [label 320 180 "middle" "No trajectory samples"]
      | not valid = [label 320 180 "middle" "Cannot plot non-finite positions"]
      | otherwise = axes ++
          [ "<polyline fill=\"none\" stroke=\"#64c8ff\" stroke-width=\"2\" points=\""
              ++ unwords [show (projectX x) ++ "," ++ show (projectY y) | (x, y) <- positions] ++ "\"/>"
          , endpoint (head positions) "#ffcf5c" "Start"
          , endpoint (last positions) "#ff8fa3" "End"
          ]
    (projectX, xTicks) = axis 88 592 (map fst positions)
    (projectY, yTicks) = axis 282 62 (map snd positions)
    axes = concatMap xTick xTicks ++ concatMap yTick yTicks ++
      [ "<path d=\"M72 48V298H608\" fill=\"none\" stroke=\"#9bdcff\"/>"
      , label 340 350 "middle" "x (m)"
      , label 22 40 "start" "y (m)"
      , label 340 330 "middle" "Independent axis scales; gold: start / pink: end"
      ]
    xTick (pixel, value) = [grid pixel 48 pixel 298, label pixel 314 "middle" (number value)]
    yTick (pixel, value) = [grid 72 pixel 608 pixel, label 66 (pixel + 4) "end" (number value)]
    grid :: Double -> Double -> Double -> Double -> String
    grid x1 y1 x2 y2 = "<path d=\"M" ++ show x1 ++ " " ++ show y1 ++ "L"
      ++ show x2 ++ " " ++ show y2 ++ "\" stroke=\"#24415e\"/>"
    endpoint (x, y) color name = "<circle cx=\"" ++ show (projectX x) ++ "\" cy=\""
      ++ show (projectY y) ++ "\" r=\"4\" fill=\"" ++ color ++ "\"><title>"
      ++ name ++ ": x=" ++ number x ++ " m; y=" ++ number y ++ " m</title></circle>"

-- Normalize before subtraction so opposite large finite positions do not
-- overflow the domain span. Include zero and give stationary data a domain.
axis :: Double -> Double -> [Double] -> (Double -> Double, [(Double, Double)])
axis start end values = (project, ticks)
  where
    magnitude = maximum (0 : map abs values)
    unit = if magnitude == 0 then 1 else magnitude
    scaled = 0 : map (/ unit) values
    lower = if magnitude == 0 then -0.5 else minimum scaled
    upper = if magnitude == 0 then 0.5 else maximum scaled
    project value = start + ((value / unit - lower) / (upper - lower)) * (end - start)
    ticks = [(start + fraction * (end - start), ((1 - fraction) * lower + fraction * upper) * unit)
      | fraction <- [0, 0.25, 0.5, 0.75, 1]]

number :: Double -> String
number value = showGFloat (Just 3) value ""

label :: Double -> Double -> String -> String -> String
label x y anchor value = "<text x=\"" ++ show x ++ "\" y=\"" ++ show y
  ++ "\" text-anchor=\"" ++ anchor ++ "\" fill=\"#d7f2ff\" font-family=\"sans-serif\" font-size=\"12\">"
  ++ xmlText value ++ "</text>"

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

