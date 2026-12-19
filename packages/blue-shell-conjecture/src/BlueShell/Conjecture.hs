module BlueShell.Conjecture (Status(..), Conjecture(..), evaluateSpeedHypothesis) where

import BlueShell.Core
  ( GameId
  , mechanicsFor, mechanicsSpeed, parameterValue, parameterUncertainty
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
