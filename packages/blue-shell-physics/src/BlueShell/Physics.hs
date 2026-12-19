module BlueShell.Physics (Acceleration, gameAcceleration, rk4Step, simulate, trajectoryDistance) where

import BlueShell.Core

type Acceleration = TrajectoryState -> Velocity

gameAcceleration :: GameId -> Acceleration
gameAcceleration game _ = Velocity (MetresPerSecond acceleration) (MetresPerSecond 0)
  where
    acceleration = parameterValue (mechanicsAcceleration (mechanicsFor game))

rk4Step :: Seconds -> Acceleration -> TrajectoryState -> TrajectoryState
rk4Step (Seconds dt) acceleration state = advance dt (combine k1 k2 k3 k4) state
  where
    k1 = derivative acceleration state
    k2 = derivative acceleration (advance (dt / 2) k1 state)
    k3 = derivative acceleration (advance (dt / 2) k2 state)
    k4 = derivative acceleration (advance dt k3 state)
    combine = averageDerivative

simulate :: Int -> Seconds -> Acceleration -> TrajectoryState -> [TrajectoryState]
simulate count step acceleration start = take (count + 1) (iterate (rk4Step step acceleration) start)

trajectoryDistance :: TrajectoryState -> Double
trajectoryDistance state = sqrt (x * x + y * y)
  where
    Metres x = positionX (statePosition state)
    Metres y = positionY (statePosition state)

data Derivative = Derivative Velocity Velocity

derivative :: Acceleration -> TrajectoryState -> Derivative
derivative acceleration state = Derivative (stateVelocity state) (acceleration state)

advance :: Double -> Derivative -> TrajectoryState -> TrajectoryState
advance dt (Derivative velocity acceleration) state = state
  { stateTime = Seconds (t + dt)
  , statePosition = Position (Metres (x + dt * vx)) (Metres (y + dt * vy))
  , stateVelocity = Velocity (MetresPerSecond (initialVx + dt * ax)) (MetresPerSecond (initialVy + dt * ay))
  }
  where
    Seconds t = stateTime state
    Position (Metres x) (Metres y) = statePosition state
    Velocity (MetresPerSecond initialVx) (MetresPerSecond initialVy) = stateVelocity state
    Velocity (MetresPerSecond vx) (MetresPerSecond vy) = velocity
    Velocity (MetresPerSecond ax) (MetresPerSecond ay) = acceleration

averageDerivative :: Derivative -> Derivative -> Derivative -> Derivative -> Derivative
averageDerivative (Derivative v1 a1) (Derivative v2 a2) (Derivative v3 a3) (Derivative v4 a4) = Derivative (avg v1 v2 v3 v4) (avg a1 a2 a3 a4)
  where
    avg (Velocity (MetresPerSecond x1) (MetresPerSecond y1)) (Velocity (MetresPerSecond x2) (MetresPerSecond y2)) (Velocity (MetresPerSecond x3) (MetresPerSecond y3)) (Velocity (MetresPerSecond x4) (MetresPerSecond y4)) = Velocity (MetresPerSecond ((x1 + 2 * x2 + 2 * x3 + x4) / 6)) (MetresPerSecond ((y1 + 2 * y2 + 2 * y3 + y4) / 6))
