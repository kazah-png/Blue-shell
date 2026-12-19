#!/usr/bin/env sh
set -eu
cabal build all
cabal test all

