"""Rational scale factors and exact conversion in typed dimension systems."""

from std.bit import count_trailing_zeros, rotate_bits_right
from std.collections import ImmSpan, MutSpan
from ._lane_mask import _lane_mask
from .dimension_system import _Basis, _DimensionType, Dimension
from .rational import Rational, RationalError
from .static_ratio import StaticRatio, _gcd


union UnitCountError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid destination length or first invalid integral reading."""

    case length_mismatch()
    case inexact(Int)
    case overflow(Int)


def _odd_inverse[odd: UInt64]() -> UInt64:
    # Each iteration squares the error 1 - odd*x modulo 2^64.
    comptime assert odd & 1 == 1
    var x = UInt64(1)
    comptime for _ in range(6):
        x *= UInt64(2) - odd * x
    return x


def _rescale_counts[
    a: Int128, b: Int128, width: Int
](values: ImmSpan[Int64, _], output: MutSpan[Int64, _]) raises UnitCountError:
    comptime assert width in (1, 2, 4, 8, 16), "invalid unit count width"
    if len(values) != len(output):
        raise UnitCountError.length_mismatch()
    var src = values.unsafe_ptr()
    var dst = output.unsafe_ptr()
    # For exact input b*k, both b*k and a*k must be representable.
    comptime magnitude = Int128(Int64.max) + 1
    comptime bound = max(a, b)
    comptime offset = UInt64(magnitude // bound)
    comptime limit = offset + UInt64((magnitude - 1) // bound)
    comptime divisor = UInt64(b) if b <= magnitude else UInt64(1)
    comptime shift = Int(count_trailing_zeros(divisor))
    comptime inverse = _odd_inverse[divisor >> UInt64(shift)]()
    comptime for checking in [True, False]:
        comptime if checking and a == 1 and b == 1:
            continue
        var i = 0
        comptime for w in [width, 1]:
            comptime V = SIMD[.uint64, w]
            while len(values) - i >= w:
                # SAFETY: equal lengths and w complete elements remain.
                var x = src.unsafe_load[width=w](i)
                comptime if checking:
                    var bits = x.cast[.uint64]()
                    # Undo the odd factor, bias k into [0,limit], then
                    # rotate any low remainder bits above the valid interval.
                    var biased = bits * V(inverse) + V(offset << UInt64(shift))
                    var failed = rotate_bits_right[shift](biased).gt(V(limit))
                    if failed.reduce_or():
                        var first = Int(
                            count_trailing_zeros(_lane_mask(failed))
                        )
                        if Int128(x[first]) % b != 0:
                            raise UnitCountError.inexact(i + first)
                        raise UnitCountError.overflow(i + first)
                else:
                    # k is exact, so arithmetic shift then one wrapping
                    # multiply gives the signed result's bit pattern.
                    comptime multiplier = inverse * UInt64(a)
                    var result = (x >> SIMD[.int64, w](Int64(shift))).cast[
                        .uint64
                    ]() * V(multiplier)
                    dst.unsafe_store[width=w](i, result.cast[.int64]())
                i += w


def _rescale[
    n: Int128, d: Int128
](x: Rational) raises RationalError -> Rational:
    # Each input factor is a product of two positive Int scale terms.
    comptime g = _gcd(n, d)
    comptime a = n // g
    comptime b = d // g
    comptime if a == b:
        return x
    elif a <= Int128(Int.max) and b <= Int128(Int.max):
        return x * Rational._canonical(Rational.W(a), Rational.W(b))
    else:
        if x.numerator() == 0:
            return Rational()
        var top = Int128(x.numerator())
        var bottom = Int128(x.denominator())
        var h = _gcd(top, b)
        var k = _gcd(bottom, a)
        var left = a // k
        var right = b // h
        # The remaining x factors have magnitude at least one.
        if left > Int128(Int.max) + 1 or right > Int128(Int.max):
            raise RationalError.overflow
        return Rational._canonical(
            Rational.W((top // h) * left), Rational.W((bottom // k) * right)
        )


comptime _component[D: _DimensionType, i: Int] = D._at[i]()


comptime ExactUnit[D: _DimensionType, n: Int = 1, d: Int = 1] = _Unit[
    D.Basis,
    StaticRatio[n, d].numerator,
    StaticRatio[n, d].denominator,
    *ParameterList.Tabulate[D.Basis.rank, _component[D, _]](),
]


struct _Unit[System: _Basis, n: Int, d: Int, *powers: Int](
    ImplicitlyCopyable, Writable
):
    """Use ExactUnit[Dim,n,d] for a positive multiple of a coherent unit.

    Own no runtime fields. Scale is a reduced StaticRatio. Dim gives
    the precise dimension of compatible source and destination readings.
    """

    comptime Dim = Dimension[Self.System, *Self.powers]
    comptime Scale = StaticRatio[Self.n, Self.d]

    def __init__(out self):
        """Check the dimension and require a positive scale at compile time."""
        Self.Dim._validate()
        comptime assert Self.n > 0 and Self.d > 0, "unit scale must be positive"

    comptime Quantity = _Quantity[Self.System, Self.n, Self.d, *Self.powers]

    def quantity(self, reading: Rational) -> Self.Quantity:
        """Own an exact reading in this unit in O(1) time and space."""
        return Self.Quantity(reading)

    def convert[
        m: Int, e: Int, *target: Int
    ](
        self, x: Rational, to: _Unit[Self.System, m, e, *target]
    ) raises RationalError -> Rational:
        """Return the exact reading in a unit with the same dimension.

        Raise overflow only for an unrepresentable reduced result. Use
        O(log M) word operations for maximum operand magnitude M and O(1)
        space, without allocating or modifying the input.
        """
        comptime assert (
            Self.Dim == Dimension[Self.System, *target]
        ), "incompatible unit dimensions"
        return _rescale[Int128(Self.n) * Int128(e), Int128(Self.d) * Int128(m)](
            x
        )

    def convert_counts[
        m: Int, e: Int, //, width: Int = 1, *target: Int
    ](
        self,
        values: ImmSpan[Int64, _],
        to: _Unit[Self.System, m, e, *target],
        output: MutSpan[Int64, _],
    ) raises UnitCountError:
        """Write exact signed counts into an equal-length borrowed span.

        Validate the length and then each reading before writing. Report
        the first fractional result or overflow by index. Empty is valid.
        O(n) time and O(width) scratch with widths 1, 2, 4, 8 and 16.
        """
        comptime assert (
            Self.Dim == Dimension[Self.System, *target]
        ), "incompatible unit dimensions"
        comptime a = Int128(Self.n) * Int128(e)
        comptime b = Int128(Self.d) * Int128(m)
        comptime g = _gcd(a, b)
        _rescale_counts[a // g, b // g, width](values, output)

    def write_to(self, mut writer: Some[Writer]):
        """Append any nonunit scale, then the dimension in system order."""
        comptime if Self.n != Self.d:
            writer.write(Self.Scale(), " ")
        writer.write(Self.Dim())


comptime _Wide = Scalar[.int256]


def _wide_sum[
    a: Int128, b: Int128, subtract: Bool
](x: Rational, y: Rational) raises RationalError -> Rational:
    # Each scaled cross product has magnitude below 2^(63+126+63).
    var p = _Wide(x.numerator()) * _Wide(a) * _Wide(y.denominator())
    var q = _Wide(y.numerator()) * _Wide(b) * _Wide(x.denominator())
    var t = p - q if subtract else p + q
    var magnitude = -t if t < 0 else t
    var den = Int128(x.denominator()) * Int128(y.denominator())
    var h = _gcd(Int128(magnitude % _Wide(den)), den)
    var top = magnitude // _Wide(h)
    if top > _Wide(Int64.max) + 1:
        raise RationalError.overflow
    var n = Rational.W(top)
    return Rational._canonical(-n if t < 0 else n, Rational.W(den // h))


def _mixed_sum[
    n: Int128, d: Int128, subtract: Bool
](x: Rational, y: Rational) raises RationalError -> Rational:
    comptime g = _gcd(n, d)
    comptime a = n // g
    comptime b = d // g
    comptime if a == b:
        return x._sum[subtract](y)
    else:
        var p: Rational
        var q: Rational
        try:
            p = _rescale[a, 1](x)
            q = _rescale[b, 1](y)
        except:
            # Even an unrepresentable operand can cancel in the final sum.
            return _wide_sum[a, b, subtract](x, y)
        return p._sum[subtract](q)


struct _Quantity[System: _Basis, n: Int, d: Int, *powers: Int](
    Comparable, ImplicitlyCopyable, Writable
):
    """One owned Rational in a static ExactUnit, constructed as Unit.Quantity.

    Arithmetic returns new values in O(log(1+M)) word operations for
    maximum magnitude M and constant space. Overflow concerns the final
    reduced reading. The compiler checks all result dimensions and scales.
    """

    comptime Unit = _Unit[Self.System, Self.n, Self.d, *Self.powers]
    comptime Dim = Self.Unit.Dim
    comptime Scale = Self.Unit.Scale
    var _reading: Rational

    def __init__(out self, reading: Rational):
        """Own reading without conversion in O(1)."""
        _ = Self.Unit()
        self._reading = reading

    @implicit
    def __init__[
        m: Int, e: Int, *other: Int
    ](out self, rhs: _Quantity[Self.System, m, e, *other]):
        """Accept equivalent symbolic units in O(1), with no rescaling."""
        comptime assert (
            Self.Unit == _Unit[Self.System, m, e, *other]
        ), "quantity unit mismatch"
        self._reading = rhs._reading

    def value(self) -> Rational:
        """Return a copy in the current unit in O(1)."""
        return self._reading

    def to[
        m: Int, e: Int, *other: Int
    ](
        self, target: _Unit[Self.System, m, e, *other]
    ) raises RationalError -> _Quantity[Self.System, m, e, *other]:
        """Convert to another unit of this dimension, checking the result."""
        return target.quantity(Self.Unit().convert(self._reading, target))

    def write_to(self, mut writer: Some[Writer]):
        """Append reading and unit in O(rank + output bytes)."""
        writer.write(self._reading, " [", Self.Unit(), "]")

    def __neg__(self) raises RationalError -> Self:
        """Negate the reading in O(1), rejecting the signed minimum."""
        return Self(-self._reading)

    comptime _Tick[m: Int, e: Int] = Self.Scale._Common[m, e]

    @staticmethod
    def _checked_tick[m: Int, e: Int, *other: Int]() -> Int:
        comptime assert (
            Self.Dim == Dimension[Self.System, *other]
        ), "incompatible quantity dimensions"
        return Self._Tick[m, e].numerator

    comptime _Common[m: Int, e: Int, *other: Int] = _Quantity[
        Self.System,
        Self._checked_tick[m, e, *other](),
        Self._Tick[m, e].denominator,
        *Self.powers,
    ]

    def __add__[
        m: Int, e: Int, *other: Int
    ](
        self, rhs: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self._Common[m, e, *other]:
        """Add like dimensions in the greatest common tick."""
        return Self._Common[m, e, *other](
            _mixed_sum[
                Int128(Self.n) * Int128(e), Int128(Self.d) * Int128(m), False
            ](self._reading, rhs._reading)
        )

    def __sub__[
        m: Int, e: Int, *other: Int
    ](
        self, rhs: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self._Common[m, e, *other]:
        """Subtract like dimensions in the greatest common tick."""
        return Self._Common[m, e, *other](
            _mixed_sum[
                Int128(Self.n) * Int128(e), Int128(Self.d) * Int128(m), True
            ](self._reading, rhs._reading)
        )

    comptime _Product[m: Int, e: Int, *other: Int] = _Quantity[
        Self.System,
        Self.Scale._Product[m, e].numerator,
        Self.Scale._Product[m, e].denominator,
        *Self.Dim._combine[1, *other].exponents,
    ]
    comptime _Quotient[m: Int, e: Int, *other: Int] = _Quantity[
        Self.System,
        Self.Scale._Quotient[m, e].numerator,
        Self.Scale._Quotient[m, e].denominator,
        *Self.Dim._combine[-1, *other].exponents,
    ]

    def __mul__[
        m: Int, e: Int, *other: Int
    ](
        self, rhs: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self._Product[m, e, *other]:
        """Multiply readings, units and scales in the same system."""
        return Self._Product[m, e, *other](self._reading * rhs._reading)

    def __truediv__[
        m: Int, e: Int, *other: Int
    ](
        self, rhs: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self._Quotient[m, e, *other]:
        """Divide readings, units and scales, rejecting a zero divisor."""
        return Self._Quotient[m, e, *other](self._reading / rhs._reading)

    def compare[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Int:
        """Return -1, 0 or 1 for like dimensions by exact products in O(1)."""
        comptime assert (
            Self.Dim == Dimension[Self.System, *other]
        ), "incompatible quantity dimensions"
        comptime left = Int128(Self.n) * Int128(e)
        comptime right = Int128(Self.d) * Int128(m)
        comptime g = _gcd(left, right)
        var x = self._reading
        var y = rhs._reading
        var p = _Wide(x.numerator()) * _Wide(left // g) * _Wide(y.denominator())
        var q = (
            _Wide(y.numerator()) * _Wide(right // g) * _Wide(x.denominator())
        )
        return Int(p > q) - Int(p < q)

    def __eq__(self, rhs: Self) -> Bool:
        """Compare same-unit readings in O(1)."""
        return self._reading == rhs._reading

    def __lt__(self, rhs: Self) -> Bool:
        """Order same-unit readings in O(1)."""
        return self._reading < rhs._reading

    def __eq__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) == 0

    def __ne__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) != 0

    def __lt__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) < 0

    def __le__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) <= 0

    def __gt__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) > 0

    def __ge__[
        m: Int, e: Int, *other: Int
    ](self, rhs: _Quantity[Self.System, m, e, *other]) -> Bool:
        """Compare readings of like dimension without rounding in O(1)."""
        return self.compare(rhs) >= 0
