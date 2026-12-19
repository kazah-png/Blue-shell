module BlueShell.Viz (trajectoryCsv, svgPolyline, trajectorySvg) where

import BlueShell.Core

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


