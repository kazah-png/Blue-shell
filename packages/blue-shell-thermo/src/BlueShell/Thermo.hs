module BlueShell.Thermo (ThermalInputs(..), EnergyLedger(..), energyLedger) where

import BlueShell.Core

data ThermalInputs = ThermalInputs
  { thermalMass :: Kilograms
  , thermalSpeed :: MetresPerSecond
  , thermalArea :: Double
  , thermalTemperature :: Kelvin
  , thermalAmbient :: Kelvin
  , thermalHeatCoefficient :: Double
  , thermalEmissivity :: Double
  , thermalDuration :: Seconds
  } deriving (Eq, Read, Show)

data EnergyLedger = EnergyLedger
  { kineticImpact :: Joules
  , convectiveLoss :: Joules
  , radiativeLoss :: Joules
  , dissipatedEnergy :: Joules
  , entropyProduction :: Double
  , exergyEfficiency :: Double
  } deriving (Eq, Read, Show)

energyLedger :: ThermalInputs -> EnergyLedger
energyLedger inputs = EnergyLedger kinetic convection radiation dissipated entropy efficiency
  where
    Kilograms mass = thermalMass inputs
    MetresPerSecond speed = thermalSpeed inputs
    area = thermalArea inputs
    Kelvin temperature = thermalTemperature inputs
    Kelvin ambient = thermalAmbient inputs
    Seconds duration = thermalDuration inputs
    kinetic = Joules (0.5 * mass * speed * speed)
    convection = Joules (thermalHeatCoefficient inputs * area * (temperature - ambient) * duration)
    radiation = Joules (thermalEmissivity inputs * 5.670374419e-8 * area * (temperature ** 4 - ambient ** 4) * duration)
    Joules lost = addJoules convection radiation
    dissipated = Joules (max 0 lost)
    entropy = lost / max 1 ambient
    Joules impact = kinetic
    efficiency = if impact <= 0 then 0 else max 0 (1 - lost / impact)

addJoules :: Joules -> Joules -> Joules
addJoules (Joules first) (Joules second) = Joules (first + second)

