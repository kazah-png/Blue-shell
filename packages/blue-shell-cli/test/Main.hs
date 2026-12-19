module Main (main) where

import BlueShell.Core

main :: IO ()
main = if length allGames == 7 then pure () else fail "CLI registry integration"

