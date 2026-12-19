module BlueShell.Core
  ( GameId(..), allGames, gameName
  , Provenance(..), Parameter(..), parameter
  , Metres(..), Seconds(..), MetresPerSecond(..), Kilograms(..), Joules(..), Kelvin(..)
  , Position(..), Velocity(..), TrajectoryState(..), initialState
  , GameMechanics(..), mechanicsFor
  ) where

data GameId = MK64 | DoubleDash | DS | Wii | Seven | Eight | World
  deriving (Eq, Ord, Enum, Bounded, Read, Show)

allGames :: [GameId]
allGames = [minBound .. maxBound]

gameName :: GameId -> String
gameName MK64 = "Mario Kart 64"
gameName DoubleDash = "Mario Kart: Double Dash!!"
gameName DS = "Mario Kart DS"
gameName Wii = "Mario Kart Wii"
gameName Seven = "Mario Kart 7"
gameName Eight = "Mario Kart 8"
gameName World = "Mario Kart World"

data Provenance = EngineConstant | FittedParameter | ObservedValue | DerivedValue | Conjecture
  deriving (Eq, Ord, Read, Show)

data Parameter = Parameter
  { parameterName :: String
  , parameterValue :: Double
  , parameterUnit :: String
  , parameterProvenance :: Provenance
  , parameterUncertainty :: Double
  } deriving (Eq, Read, Show)

parameter :: String -> Double -> String -> Provenance -> Double -> Parameter
parameter = Parameter

newtype Metres = Metres Double deriving (Eq, Ord, Read, Show)
newtype Seconds = Seconds Double deriving (Eq, Ord, Read, Show)
newtype MetresPerSecond = MetresPerSecond Double deriving (Eq, Ord, Read, Show)
newtype Kilograms = Kilograms Double deriving (Eq, Ord, Read, Show)
newtype Joules = Joules Double deriving (Eq, Ord, Read, Show)
newtype Kelvin = Kelvin Double deriving (Eq, Ord, Read, Show)

data Position = Position { positionX :: Metres, positionY :: Metres } deriving (Eq, Read, Show)
data Velocity = Velocity { velocityX :: MetresPerSecond, velocityY :: MetresPerSecond } deriving (Eq, Read, Show)
data TrajectoryState = TrajectoryState
  { stateTime :: Seconds
  , statePosition :: Position
  , stateVelocity :: Velocity
  } deriving (Eq, Read, Show)

initialState :: TrajectoryState
initialState = TrajectoryState (Seconds 0) (Position (Metres 0) (Metres 0)) (Velocity (MetresPerSecond 0) (MetresPerSecond 0))

data GameMechanics = GameMechanics
  { mechanicsGame :: GameId
  , mechanicsFlightModel :: String
  , mechanicsTargetRank :: Int
  , mechanicsSpeed :: Parameter
  , mechanicsAcceleration :: Parameter
  } deriving (Eq, Read, Show)

mechanicsFor :: GameId -> GameMechanics
mechanicsFor selectedGame = case selectedGame of
  MK64 -> entry selectedGame "ground-hugging" 1 32 7
  DoubleDash -> entry selectedGame "aerial-hover" 2 34 8
  DS -> entry selectedGame "aerial-refined-targeting" 1 36 8
  Wii -> entry selectedGame "aerial-refined-targeting" 1 38 9
  Seven -> entry selectedGame "aerial-refined-targeting" 1 40 9
  Eight -> entry selectedGame "ground-homing" 1 42 10
  World -> entry selectedGame "qualitative-pending-observations" 1 42 10
  where
    entry game model rank speed acceleration = GameMechanics game model rank
      (parameter "nominal speed" speed "m/s" FittedParameter 0.15)
      (parameter "nominal acceleration" acceleration "m/s^2" FittedParameter 0.20)
