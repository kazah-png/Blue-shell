module Main (main) where

import BlueShell.Core
import BlueShell.Physics

main :: IO ()
main = do
  let acceleration = gameAcceleration MK64
      result = rk4Step (Seconds 1) acceleration initialState
  assert (trajectoryDistance result > 0) "integrator advances position"
  assert (length (simulate 10 (Seconds 0.1) acceleration initialState) == 11) "simulation emits initial state"
  assert (simulate 0 (Seconds 0.1) acceleration initialState == [initialState]) "zero steps preserve initial state"
  mapM_ checkConstantAcceleration [1, 10, 50, 100]
  let start = TrajectoryState (Seconds 3)
        (Position (Metres 2) (Metres (-4)))
        (Velocity (MetresPerSecond 3) (MetresPerSecond 2))
      twoAxisAcceleration _ = Velocity (MetresPerSecond (-2)) (MetresPerSecond 4)
  assertState "two-axis acceleration from moving state" (5, 4, 8, -1, 10)
    (rk4Step (Seconds 2) twoAxisAcceleration start)
  assertState "zero acceleration preserves velocity" (5, 8, 0, 3, 2)
    (rk4Step (Seconds 2) (const (Velocity (MetresPerSecond 0) (MetresPerSecond 0))) start)
  -- For a(t) = t from rest: v(t) = t^2 / 2 and x(t) = t^3 / 6.
  -- This checks that intermediate RK4 stages advance time as well as position.
  assertState "time-dependent acceleration" (2, 4 / 3, 0, 2, 0)
    (rk4Step (Seconds 2) timeAcceleration initialState)

checkConstantAcceleration :: Int -> IO ()
checkConstantAcceleration count = do
  let step = 5 / fromIntegral count
      states = simulate count (Seconds step) (gameAcceleration MK64) initialState
  -- Independent closed-form oracle: x = a*t^2/2, v = a*t, a = 7, t = 5.
  assertState ("constant acceleration with " ++ show count ++ " steps")
    (5, 87.5, 0, 35, 0) (last states)

timeAcceleration :: Acceleration
timeAcceleration state = Velocity (MetresPerSecond time) (MetresPerSecond 0)
  where
    Seconds time = stateTime state

assertState :: String -> (Double, Double, Double, Double, Double) -> TrajectoryState -> IO ()
assertState label (expectedTime, expectedX, expectedY, expectedVx, expectedVy) state = do
  let Seconds time = stateTime state
      Position (Metres x) (Metres y) = statePosition state
      Velocity (MetresPerSecond vx) (MetresPerSecond vy) = stateVelocity state
  mapM_ (\(field, expected, actual) ->
    assert (abs (actual - expected) <= 1e-9)
      (label ++ ": " ++ field ++ " expected " ++ show expected ++ ", got " ++ show actual))
    [("time", expectedTime, time), ("x", expectedX, x), ("y", expectedY, y),
     ("vx", expectedVx, vx), ("vy", expectedVy, vy)]

assert :: Bool -> String -> IO ()
assert condition message = if condition then pure () else fail message
