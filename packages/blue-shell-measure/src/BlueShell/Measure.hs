module BlueShell.Measure
  ( Interval(..), intervalWidth, convertDistance, convertDistanceChecked, relativeScale
  , eventDurationChecked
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
  | not (validInterval calibration && validInterval distance) = Left "Scale and displacement intervals must be finite and ordered."
  | intervalLow calibration <= 0 = Left "A physical calibration scale must be strictly positive."
  | any (not . finite) products = Left "Converted endpoints exceed the finite numeric range."
  | any underflows pairs = Left "A nonzero converted endpoint underflows to zero."
  | otherwise = Right (convertDistance calibration distance)
  where
    pairs = corners calibration distance
    products = [scale * value | (scale, value) <- pairs]
    underflows (scale, value) = scale /= 0 && value /= 0 && scale * value == 0

-- | Duration range from uncertain start and end times in the same clock/unit.
-- Windows must be ordered and non-overlapping (touching endpoints are allowed).
-- Signed source timestamps are valid. This does not identify events, establish
-- clock calibration, or model dependence between their uncertainties. Ordinary
-- Double subtraction does not produce certified outward-rounded bounds.
eventDurationChecked :: Interval -> Interval -> Either String Interval
eventDurationChecked start end
  | not (validInterval start && validInterval end) = Left "Event windows must be finite and ordered."
  | intervalHigh start > intervalLow end = Left "The end window must not precede or overlap the start window."
  | not (finite shortest && finite longest) = Left "Event duration exceeds the finite numeric range."
  | otherwise = Right (Interval shortest longest)
  where
    shortest = intervalLow end - intervalHigh start
    longest = intervalHigh end - intervalLow start

validInterval :: Interval -> Bool
validInterval interval = finite (intervalLow interval) && finite (intervalHigh interval)
  && intervalLow interval <= intervalHigh interval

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

