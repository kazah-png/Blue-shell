module BlueShell.Viz (trajectoryCsv, svgPolyline) where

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

