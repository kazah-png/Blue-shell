module Main (main) where

import BlueShell.Core
import BlueShell.Data

main :: IO ()
main = do
  let experiment = Experiment "smoke" MK64 7 "local" [initialState]
  assert (renderExperiment experiment == "smoke,MK64,7,local,1") "experiment rendering"
  assert (reproducibilityHeader == "experiment_id,game,seed,git_commit,observation_count") "reproducibility header"

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
