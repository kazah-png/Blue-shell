# Thermodynamic model

The energy ledger uses SI quantities represented by named newtypes. Propulsion work is an input assumption. Kinetic impact energy is `0.5 * m * v^2`. Convective cooling is `h * A * (T - T_air) * dt`; radiative cooling is `epsilon * sigma * A * (T^4 - T_air^4) * dt`. Entropy production is approximated as dissipated heat divided by air temperature.

The frequently repeated 617 kJ figure is not embedded as a fact. A future calibration may compare an assumed source energy and a shock-wave partition, but the result must retain its assumptions and uncertainty interval.

