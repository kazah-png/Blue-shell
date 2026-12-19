module BlueShell.Data (Experiment(..), renderExperiment, reproducibilityHeader) where

import BlueShell.Core

data Experiment = Experiment
  { experimentId :: String
  , experimentGame :: GameId
  , experimentSeed :: Integer
  , experimentCommit :: String
  , experimentObservations :: [TrajectoryState]
  } deriving (Eq, Read, Show)

renderExperiment :: Experiment -> String
renderExperiment experiment = experimentId experiment ++ "," ++ show (experimentGame experiment) ++ "," ++ show (experimentSeed experiment) ++ "," ++ experimentCommit experiment ++ "," ++ show (length (experimentObservations experiment))

reproducibilityHeader :: String
reproducibilityHeader = "experiment_id,game,seed,git_commit,observation_count"

