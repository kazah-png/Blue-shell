module Main (main) where

import BlueShell.Core
import BlueShell.Viz

main :: IO ()
main = do
  let svg = trajectorySvg [initialState]
  assert ("<svg" `prefixOf` svg) "trajectory SVG has root element"
  assert ("<polyline" `contains` svg) "trajectory SVG has plotted path"

prefixOf :: String -> String -> Bool
prefixOf prefix value = take (length prefix) value == prefix

contains :: String -> String -> Bool
contains needle value = any (prefixOf needle) (tails value)

tails :: [a] -> [[a]]
tails [] = [[]]
tails value@(_ : rest) = value : tails rest

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message

