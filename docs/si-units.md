# SI quantities and temperature

For other application-defined bases, see [custom dimensions](custom-dimensions.md).

Use [`SI.Length(400)`](../examples/si_quantity.mojo) for 400 metres.
The value stores one finite `Float64`. Its dimension is part of the
type. `value()` returns the reading in coherent SI units. Operations
leave the operands intact and allocate no memory. `String` formatting
includes the nonzero base units, for example `10.0 m^2 kg s^-3`.

## Choosing a dimension

The parameters of `SIQuantity[L,M,T,I,K,N,J]` are integer powers in
the order below. Omitted trailing powers are zero. Every exponent
must be within −1024…1024, including those of a result.

| Position | Meaning | Unit | Type |
|---|---|---|---|
| L | Length | m | `SI.Length` |
| M | Mass | kg | `SI.Mass` |
| T | Time | s | `SI.Time` |
| I | Electric current | A | `SI.Current` |
| K | Temperature **difference** | K | `SI.TemperatureDelta` |
| N | Amount of substance | mol | `SI.Amount` |
| J | Luminous intensity | cd | `SI.LuminousIntensity` |

A length divided by time has type `SI.Velocity`, also spelled
`SIQuantity[1,0,-1]`. Multiplying by time produces a length again.
A ratio of two lengths produces `SI.Scalar`, whose dimension
is all zero. The [derived units example](../examples/derived_units.mojo)
uses `SI.Acceleration`, `SI.Force` and `SI.Energy`. The same
rules apply to areas, volumes, frequency, pressure and power.
Quantities of the same dimension are interchangeable, even if an
application gives them different meanings.

Only equal dimensions add, subtract or compare. Multiply or divide
by a `Float64` on the right to preserve the dimension. The
`power[p]()` exponent is an integer between −1024 and 1024.
The zeroth power gives one, even for zero. Negative powers require
a nonzero base. A `root[p]()` requires 1 ≤ p ≤ 1024 and each
dimension exponent must be divisible by p. Odd roots accept
negative readings. Powers take O(log(2+|p|)) multiplications.
Other numeric operations take constant time and storage.

## Scaled readings

The factor in [`ScaledUnit[SI.Length](1000)`](../examples/scaled_unit.mojo)
is the number of metres per kilometre. Use `quantity(5)` to obtain
5000 metres and `reading(length)` to convert a length back into
kilometres. `kilometres.convert(5, miles)` converts the number in
one step. Both arguments must refer to the same quantity type.
The result rounds the exact ratio of the supplied binary64 values
once to nearest, breaking ties to even. For example, a factor
written as `0.01` has already been rounded to binary64.

To use application units, implement `QuantityValue` with checked
construction from a canonical finite reading and a `value()`
accessor. See the [points example](../tests/test_scaled_unit.mojo).
The cost of these methods adds to the constant numeric work.
The scale owns a positive finite factor and holds no quantities.

## Absolute temperature

[`AbsoluteTemperature`](../examples/absolute_temperature.mojo) takes
kelvins. Use `from_celsius` or `from_fahrenheit` for readings with
other origins. The lower limits are 0 K, −273.15 °C and −459.67 °F.
A difference between two temperatures has type `SI.TemperatureDelta`.
A rise of 18 °F means ten kelvins. Use a linear factor of 5/9 for
that rise. A temperature plus or minus a difference produces a new
temperature. Adding two absolute readings fails at compile time.

## Failures and precision

`UnitError` distinguishes invalid scale, nonfinite input, overflow,
rounding a nonzero product or quotient to zero, division by zero,
an even root of a negative value and a temperature below absolute
zero. A representable subnormal is valid. Equality compares the
stored readings directly. Use a tolerance when comparing results
from different calculation paths, especially for affine conversions
and roots. See [measurements and boundary tests](f-series/review-wave28.md).
