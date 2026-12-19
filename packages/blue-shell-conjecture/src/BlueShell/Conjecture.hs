module BlueShell.Conjecture (Status(..), Conjecture(..), evaluateSpeedHypothesis) where

import BlueShell.Core
  ( GameId, TrajectoryState, Seconds(..)
  , mechanicsFor, mechanicsSpeed, parameterValue, parameterUncertainty
  , stateTime
  )

data Status = Supported | Falsified | Inconclusive | FormallyProvable deriving (Eq, Read, Show)

data Conjecture = Conjecture
  { conjectureName :: String
  , conjectureStatement :: String
  , conjectureStatus :: Status
  } deriving (Eq, Read, Show)

evaluateSpeedHypothesis :: GameId -> Double -> Conjecture
evaluateSpeedHypothesis game observed = Conjecture "speed remains bounded" statement status
  where
    mechanics = mechanicsFor game
    nominal = parameterValue (mechanicsSpeed mechanics)
    statement = "Observed speed is compared with the provenance-aware nominal parameter."
    status
      | observed < 0 = Falsified
      | observed <= nominal * (1 + parameterUncertainty (mechanicsSpeed mechanics)) = Supported
      | otherwise = Inconclusive

trajectorySanity :: [TrajectoryState] -> Bool
trajectorySanity states = length states >= 2 && all nonNegative times
  where
    times = map (unwrap . stateTime) states
    unwrap (Seconds value) = value
    nonNegative value = value >= 0
