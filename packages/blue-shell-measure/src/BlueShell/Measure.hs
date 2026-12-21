module BlueShell.Measure
  ( Interval(..), intervalWidth, convertDistance, convertDistanceChecked, relativeScale
  ) where

import BlueShell.Core

data Interval = Interval { intervalLow :: Double, intervalHigh :: Double } deriving (Eq, Read, Show)

intervalWidth :: Interval -> Double
intervalWidth interval = intervalHigh interval - intervalLow interval

-- | Multiply interval endpoints, including all sign combinations. Inputs must
-- be finite and ordered; this legacy form does not report invalid input or
-- floating-point range failures. Prefer 'convertDistanceChecked' for calibration.
convertDistance :: Interval -> Interval -> Interval
convertDistance calibration distance = Interval (minimum products) (maximum products)
  where
    products = [scale * value | (scale, value) <- corners calibration distance]

-- | Convert a signed displacement using a strictly positive scale interval.
-- For example, metres per pixel times a displacement in pixels gives metres.
-- These are ordinary Double calculations, not outward-rounded certified bounds
-- or confidence intervals. The caller must establish the calibration's validity.
convertDistanceChecked :: Interval -> Interval -> Either String Interval
convertDistanceChecked calibration distance
  | not (valid calibration && valid distance) = Left "Scale and displacement intervals must be finite and ordered."
  | intervalLow calibration <= 0 = Left "A physical calibration scale must be strictly positive."
  | any (not . finite) products = Left "Converted endpoints exceed the finite numeric range."
  | any underflows pairs = Left "A nonzero converted endpoint underflows to zero."
  | otherwise = Right (convertDistance calibration distance)
  where
    valid interval = finite (intervalLow interval) && finite (intervalHigh interval)
      && intervalLow interval <= intervalHigh interval
    pairs = corners calibration distance
    products = [scale * value | (scale, value) <- pairs]
    underflows (scale, value) = scale /= 0 && value /= 0 && scale * value == 0

corners :: Interval -> Interval -> [(Double, Double)]
corners first second = [(left, right)
  | left <- [intervalLow first, intervalHigh first]
  , right <- [intervalLow second, intervalHigh second]]

finite :: Double -> Bool
finite value = not (isNaN value || isInfinite value)

relativeScale :: GameMechanics -> GameMechanics -> Double
relativeScale first second = speed second / speed first
  where
    speed = parameterValue . mechanicsSpeed

