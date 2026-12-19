module BlueShell.Measure (Interval(..), intervalWidth, convertDistance, relativeScale) where

import BlueShell.Core

data Interval = Interval { intervalLow :: Double, intervalHigh :: Double } deriving (Eq, Read, Show)

intervalWidth :: Interval -> Double
intervalWidth interval = intervalHigh interval - intervalLow interval

convertDistance :: Interval -> Interval -> Interval
convertDistance calibration distance = Interval (scale (intervalLow distance) (intervalLow calibration)) (scale (intervalHigh distance) (intervalHigh calibration))
  where
    scale distanceValue metresPerUnit = distanceValue * metresPerUnit

relativeScale :: GameMechanics -> GameMechanics -> Double
relativeScale first second = speed second / speed first
  where
    speed = parameterValue . mechanicsSpeed

