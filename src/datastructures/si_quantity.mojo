"""Compile-time SI dimensions, checked finite values and units."""
from std.math import isfinite, pow, sqrt
from std.memory import bitcast
from std.bit import count_leading_zeros
from ._exact_products import _Factor
from .integer_rounding import RoundEven


enum UnitError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid unit, measurement, or unrepresentable result."""

    case invalid_scale
    case nonfinite
    case overflow
    case underflow
    case division_by_zero
    case even_root_of_negative
    case below_absolute_zero


trait QuantityValue:
    """One linear unit family. Its canonical reading is a finite Float64.

    Implement construction and access without retaining references.
    An application may reject additional values during construction.
    Absolute scales with offsets require separate operations.
    """

    def __init__(out self, value: Float64) raises UnitError:
        """Create an independent value in canonical units."""
        ...

    def value(self) -> Float64:
        """Return the finite reading in canonical units."""
        ...


@inline(.always)
def _finite(x: Float64) raises UnitError:
    if not isfinite(x):
        raise UnitError.nonfinite


@inline(.always)
def _result(x: Float64, nonzero: Bool = False) raises UnitError -> Float64:
    if not isfinite(x):
        raise UnitError.overflow
    if nonzero and x == 0:
        raise UnitError.underflow
    return x


@inline(.always)
def _times(x: Float64, y: Float64) raises UnitError -> Float64:
    return _result(x * y, x != 0 and y != 0)


@inline(.always)
def _ratio(x: Float64, y: Float64) raises UnitError -> Float64:
    if y == 0:
        raise UnitError.division_by_zero
    return _result(x / y, x != 0)


@inline(.always)
def _power[p: Int](x: Float64) raises UnitError -> Float64:
    # Each recursion shifts off a bit of the known exponent. Avoid
    # a dynamic loop for common areas, volumes and reciprocals.
    comptime if p == 0:
        return 1
    elif p < 0:
        return _power[-p](_ratio(1, x))
    elif p == 1:
        return x
    else:
        var half = _power[p // 2](x)
        var square = _times(half, half)
        comptime if p % 2:
            return _times(square, x)
        else:
            return square


def _symbol[power: Int](mut writer: Some[Writer], symbol: StringSpan):
    comptime if power != 0:
        writer.write(" ", symbol)
        comptime if power != 1:
            writer.write("^", power)


struct SIQuantity[
    L: Int = 0,
    M: Int = 0,
    T: Int = 0,
    I: Int = 0,
    K: Int = 0,
    N: Int = 0,
    J: Int = 0,
](Comparable, ImplicitlyCopyable, QuantityValue, Writable):
    """A signed Float64 with integer SI exponents, each in −1024…1024.

    Use length, mass, time, electric current, temperature difference,
    amount of substance and luminous intensity in that order. All
    computations return fresh values without allocation or mutation.
    Operations take O(1) space and time except integer exponentiation.
    Nonfinite inputs, overflow and products or ratios rounded to zero
    from nonzero values are errors.
    """

    var _v: Float64

    def __init__(out self, value: Float64) raises UnitError:
        """Check the exponents at compile time and the finite reading at runtime.
        """
        comptime for e in [
            Self.L,
            Self.M,
            Self.T,
            Self.I,
            Self.K,
            Self.N,
            Self.J,
        ]:
            comptime assert -1024 <= e <= 1024, "SI exponent exceeds limit"
        _finite(value)
        self._v = value

    @implicit
    def __init__[
        l: Int, m: Int, t: Int, i: Int, k: Int, n: Int, j: Int
    ](out self, other: SIQuantity[l, m, t, i, k, n, j]):
        """Allow equivalent dimensions left as expressions by the parser."""
        # For example, 3 // 3 in a cube root can remain unfolded at
        # type checking. The concrete exponents must agree exactly.
        comptime assert (
            Self.L == l
            and Self.M == m
            and Self.T == t
            and Self.I == i
            and Self.K == k
            and Self.N == n
            and Self.J == j
        ), "mismatched SI dimensions"
        self._v = other._v

    def write_to(self, mut writer: Some[Writer]):
        """Append the reading and nonzero SI base-unit powers."""
        writer.write(self._v)
        _symbol[Self.L](writer, "m")
        _symbol[Self.M](writer, "kg")
        _symbol[Self.T](writer, "s")
        _symbol[Self.I](writer, "A")
        _symbol[Self.K](writer, "K")
        _symbol[Self.N](writer, "mol")
        _symbol[Self.J](writer, "cd")

    def value(self) -> Float64:
        """Return the signed reading in coherent SI units."""
        return self._v

    def __eq__(self, other: Self) -> Bool:
        """Compare two values with identical dimensions."""
        return self._v == other._v

    def __lt__(self, other: Self) -> Bool:
        """Order two values with identical dimensions."""
        return self._v < other._v

    def __neg__(self) -> Self:
        """Negate the reading while preserving every dimension."""
        var result = self
        result._v = -self._v
        return result

    def __add__(self, other: Self) raises UnitError -> Self:
        """Add same-dimension values or raise on overflow."""
        return Self(_result(self._v + other._v))

    def __sub__(self, other: Self) raises UnitError -> Self:
        """Subtract same-dimension values or raise on overflow."""
        return Self(_result(self._v - other._v))

    def __mul__(self, factor: Float64) raises UnitError -> Self:
        """Scale by a finite dimensionless reading."""
        _finite(factor)
        return Self(_times(self._v, factor))

    def __truediv__(self, factor: Float64) raises UnitError -> Self:
        """Divide by a nonzero finite dimensionless reading."""
        _finite(factor)
        return Self(_ratio(self._v, factor))

    def __mul__[
        l: Int, m: Int, t: Int, i: Int, k: Int, n: Int, j: Int
    ](
        self, other: SIQuantity[l, m, t, i, k, n, j]
    ) raises UnitError -> SIQuantity[
        Self.L + l,
        Self.M + m,
        Self.T + t,
        Self.I + i,
        Self.K + k,
        Self.N + n,
        Self.J + j,
    ]:
        """Multiply readings and add the seven exponents."""
        comptime Product = SIQuantity[
            Self.L + l,
            Self.M + m,
            Self.T + t,
            Self.I + i,
            Self.K + k,
            Self.N + n,
            Self.J + j,
        ]
        return Product(_times(self._v, other._v))

    def __truediv__[
        l: Int, m: Int, t: Int, i: Int, k: Int, n: Int, j: Int
    ](
        self, other: SIQuantity[l, m, t, i, k, n, j]
    ) raises UnitError -> SIQuantity[
        Self.L - l,
        Self.M - m,
        Self.T - t,
        Self.I - i,
        Self.K - k,
        Self.N - n,
        Self.J - j,
    ]:
        """Divide by a nonzero quantity and subtract its exponents."""
        comptime Quotient = SIQuantity[
            Self.L - l,
            Self.M - m,
            Self.T - t,
            Self.I - i,
            Self.K - k,
            Self.N - n,
            Self.J - j,
        ]
        return Quotient(_ratio(self._v, other._v))

    def power[
        p: Int
    ](self) raises UnitError -> SIQuantity[
        Self.L * p,
        Self.M * p,
        Self.T * p,
        Self.I * p,
        Self.K * p,
        Self.N * p,
        Self.J * p,
    ]:
        """Raise to p in −1024…1024 with O(log(2+abs(p))) multiplications.

        The zeroth power is dimensionless one, even for zero.
        A negative exponent requires a nonzero reading.
        """
        comptime assert -1024 <= p <= 1024, "invalid SI power"
        comptime Result = SIQuantity[
            Self.L * p,
            Self.M * p,
            Self.T * p,
            Self.I * p,
            Self.K * p,
            Self.N * p,
            Self.J * p,
        ]
        return Result(_power[p](self._v))

    def root[
        p: Int
    ](self) raises UnitError -> SIQuantity[
        Self.L // p,
        Self.M // p,
        Self.T // p,
        Self.I // p,
        Self.K // p,
        Self.N // p,
        Self.J // p,
    ]:
        """Take a real pth root when the dimensions remain integral.

        Require 1…1024 and exact exponent divisibility at compile time.
        Even roots reject negative values.
        """
        comptime assert 1 <= p <= 1024, "invalid SI root"
        comptime for e in [
            Self.L,
            Self.M,
            Self.T,
            Self.I,
            Self.K,
            Self.N,
            Self.J,
        ]:
            comptime assert e % p == 0, "fractional SI dimension"
        comptime Result = SIQuantity[
            Self.L // p,
            Self.M // p,
            Self.T // p,
            Self.I // p,
            Self.K // p,
            Self.N // p,
            Self.J // p,
        ]
        comptime if p % 2 == 0:
            if self._v < 0:
                raise UnitError.even_root_of_negative
        comptime if p == 1:
            return Result(self._v)
        elif p == 2:
            return Result(sqrt(self._v))
        else:
            var x = pow(abs(self._v), Float64(1) / Float64(p))
            return Result(-x if self._v < 0 else x)


struct SI:
    """Named coherent SI types. Derived dimensions share the same type."""

    comptime Scalar = SIQuantity[]
    comptime Length = SIQuantity[1]
    comptime Mass = SIQuantity[0, 1]
    comptime Time = SIQuantity[0, 0, 1]
    comptime Current = SIQuantity[0, 0, 0, 1]
    comptime TemperatureDelta = SIQuantity[0, 0, 0, 0, 1]
    comptime Amount = SIQuantity[0, 0, 0, 0, 0, 1]
    comptime LuminousIntensity = SIQuantity[0, 0, 0, 0, 0, 0, 1]
    comptime Area = SIQuantity[2]
    comptime Volume = SIQuantity[3]
    comptime Velocity = SIQuantity[1, 0, -1]
    comptime Acceleration = SIQuantity[1, 0, -2]
    comptime Frequency = SIQuantity[0, 0, -1]
    comptime Force = SIQuantity[1, 1, -2]
    comptime Energy = SIQuantity[2, 1, -2]
    comptime Power = SIQuantity[2, 1, -3]
    comptime Pressure = SIQuantity[-1, 1, -2]


def _order(x: UInt128) -> Int:
    var hi = UInt64(x >> 64)
    if hi:
        return 127 - Int(count_leading_zeros(hi))
    return 63 - Int(count_leading_zeros(UInt64(x)))


def _convert(
    x: Float64, source: Float64, target: Float64
) raises UnitError -> Float64:
    if x == 0 or source == target:
        return x
    if target == 1:
        return _times(x, source)
    if source == 1:
        return _ratio(x, target)
    # Exact numerator and denominator with a separate binary exponent.
    # This avoids overflow or underflow in either possible first operation.
    var a = _Factor(x)
    var b = _Factor(source)
    var c = _Factor(target)
    var top = UInt128(a.mantissa) * UInt128(b.mantissa)
    var bot = UInt128(c.mantissa)
    var scale = a.shift + b.shift - c.shift - 1074
    var order = _order(top) - _order(bot)
    if order >= 0:
        order -= Int(top < (bot << UInt128(order)))
    else:
        order -= Int((top << UInt128(-order)) < bot)
    var exponent = scale + order
    if exponent > 1023:
        raise UnitError.overflow
    if exponent < -1075:
        raise UnitError.underflow
    # Round once to a 53-bit significand or the subnormal grid. Each
    # aligned operand needs at most 107 bits, including the half-ulp case.
    var unit = max(-1074, exponent - 52)
    var shift = scale - unit
    if shift >= 0:
        top <<= UInt128(shift)
    else:
        bot <<= UInt128(-shift)
    var q = top // bot
    q += UInt128(RoundEven.increment(a.sign < 0, Bool(q & 1), top % bot, bot))
    if q == 0:
        raise UnitError.underflow
    var magnitude = UInt64(q) + (UInt64(unit + 1074) << 52)
    if magnitude >= UInt64(0x7FF0000000000000):
        raise UnitError.overflow
    return bitcast[.float64](magnitude | (UInt64(a.sign < 0) << 63))


struct ScaledUnit[Q: QuantityValue](ImplicitlyCopyable):
    """A positive scale in canonical Q units per displayed unit.

    Own one factor. No borrowed data, mutation or allocation. All numeric
    work takes O(1) time and space, plus user-defined value operations.
    """

    var _factor: Float64

    def __init__(out self, factor: Float64) raises UnitError:
        """Reject zero, negative and nonfinite scale factors."""
        if factor <= 0 or not isfinite(factor):
            raise UnitError.invalid_scale
        self._factor = factor

    def factor(self) -> Float64:
        """Return canonical units per displayed unit."""
        return self._factor

    def quantity(self, x: Float64) raises UnitError -> Self.Q:
        """Construct a canonical quantity by checked multiplication."""
        _finite(x)
        return Self.Q(_times(x, self._factor))

    def reading(self, x: Self.Q) raises UnitError -> Float64:
        """Divide a canonical quantity by the scale with range checks."""
        var v = x.value()
        _finite(v)
        return _ratio(v, self._factor)

    def convert(self, x: Float64, target: Self) raises UnitError -> Float64:
        """Return x times this factor divided by target's, rounded once.

        A finite nonzero input that would become zero or infinity raises.
        Both units must use the same canonical quantity type.
        """
        _finite(x)
        return _convert(x, self._factor, target._factor)
