"""Exact affine points and displacements. See docs/affine-units.md."""

from .dimension_system import _Basis, _DimensionType, Dimension
from .exact_unit import _Unit, _component, _rescale, _Quantity
from .big_rational import BigRational
from .rational import Rational, RationalError
from .static_ratio import StaticRatio, _gcd
from .integer_factors import _gcd_unsigned


def _expand(x: Rational) raises -> BigRational:
    return BigRational(Int(x.numerator()), Int(x.denominator()))


def _narrow(x: BigRational) raises -> Rational:
    return Rational._canonical(
        Rational.W(x.numerator().to_int()), Rational.W(x.denominator().to_int())
    )


def _absolute[
    n: Int, d: Int, o: Int, p: Int, m: Int, e: Int, u: Int, v: Int
](x: Rational) raises -> BigRational:
    var coherent = _expand(x) * BigRational(n, d) + BigRational(o, p)
    return (coherent - BigRational(u, v)) * BigRational(e, m)


@fieldwise_init
struct _Map(ImplicitlyCopyable):
    var a: Int128
    var b: Int128
    var c: Int128


def _coefficients[
    n: Int, d: Int, o: Int, p: Int, m: Int, e: Int, u: Int, v: Int
]() -> _Map:
    # Form (a*x + b)/c at compile time. c == 0 requests the general path.
    var limit = Int128(Int.max)
    var a = Int128(n) * Int128(e)
    var b = Int128(d) * Int128(m)
    var g = _gcd(a, b)
    a = a // g
    b = b // g
    if a > limit or b > limit:
        return _Map(0, 0, 0)
    var diff = Int128(o) * Int128(v) - Int128(u) * Int128(p)
    var den = Int128(p) * Int128(v)
    g = _gcd(diff, den)
    diff = diff // g
    den = den // g
    var k = _gcd(diff, Int128(m))
    var h = _gcd(den, Int128(e))
    diff = diff // k
    den = den // h
    var mul = Int128(e) // h
    var div = Int128(m) // k
    if abs(diff) > limit // mul or den > limit // div:
        return _Map(0, 0, 0)
    diff *= mul
    den *= div
    g = _gcd(b, den)
    var top = a * (den // g)
    var shift = diff * (b // g)
    var bottom = b * (den // g)
    if top > limit or abs(shift) > limit or bottom > limit:
        return _Map(0, 0, 0)
    return _Map(top, shift, bottom)


def _apply[coeff: _Map](x: Rational) raises RationalError -> Rational:
    var d = Int128(x.denominator())
    var top = coeff.a * Int128(x.numerator()) + coeff.b * d
    # gcd(top, d) == gcd(a, d) since x is reduced.
    comptime if coeff.a != 1:
        var g = _gcd_unsigned(UInt64(coeff.a), UInt64(d % coeff.a))
        if g > 1:
            top = top / Int128(g)
            d = Int128(x.denominator() / Int64(g))
    comptime if coeff.c != 1:
        var h = _gcd_unsigned(UInt64(coeff.c), UInt64(abs(top) % coeff.c))
        if h > 1:
            return Rational._canonical(
                Rational.W(top / Int128(h)),
                Rational.W(d * Int128(Int64(coeff.c) / Int64(h))),
            )
    return Rational._canonical(Rational.W(top), Rational.W(d * coeff.c))


def _coordinate[
    n: Int, d: Int, o: Int, p: Int, m: Int, e: Int, u: Int, v: Int
](x: Rational) raises RationalError -> Rational:
    comptime a = Int128(n) * Int128(e)
    comptime b = Int128(d) * Int128(m)
    comptime coeff = _coefficients[n, d, o, p, m, e, u, v]()
    comptime if o == u and p == v:
        return _rescale[a, b](x)
    elif coeff.c != 0:
        return _apply[coeff](x)
    else:
        try:
            var y = _rescale[a, b](x)
            var shift = Rational(Int64(o), Int64(p)) - Rational(
                Int64(u), Int64(v)
            )
            return y + _rescale[Int128(e), Int128(m)](shift)
        except:
            # One term can exceed Rational even if their sum fits.
            try:
                return _narrow(_absolute[n, d, o, p, m, e, u, v](x))
            except:
                raise RationalError.overflow


comptime AffineUnit[
    D: _DimensionType,
    n: Int = 1,
    d: Int = 1,
    origin_n: Int = 0,
    origin_d: Int = 1,
] = _Affine[
    D.Basis,
    StaticRatio[n, d].numerator,
    StaticRatio[n, d].denominator,
    StaticRatio[origin_n, origin_d].numerator,
    StaticRatio[origin_n, origin_d].denominator,
    *ParameterList.Tabulate[D.Basis.rank, _component[D, _]](),
]


struct _Affine[System: _Basis, n: Int, d: Int, o: Int, p: Int, *powers: Int](
    ImplicitlyCopyable, Writable
):
    """Use AffineUnit[Dim,n,d,o,p] to represent x*n/d + o/p.

    Scale and origin are reduced static ratios in the coherent system.
    The displacement unit has no offset. No runtime storage is needed.
    """

    comptime Dim = Dimension[Self.System, *Self.powers]
    comptime DeltaUnit = _Unit[Self.System, Self.n, Self.d, *Self.powers]
    comptime Scale = Self.DeltaUnit.Scale
    comptime Origin = StaticRatio[Self.o, Self.p]
    comptime Delta = Self.DeltaUnit.Quantity
    comptime Point = _Point[
        Self.System, Self.n, Self.d, Self.o, Self.p, *Self.powers
    ]

    def __init__(out self):
        """Check the dimension, signed origin and positive scale statically."""
        _ = Self.DeltaUnit()
        _ = Self.Origin()

    def point(self, reading: Rational) -> Self.Point:
        """Own one reading in this coordinate system in O(1)."""
        return Self.Point(reading)

    def convert[
        m: Int, e: Int, u: Int, v: Int, *target: Int
    ](
        self, x: Rational, to: _Affine[Self.System, m, e, u, v, *target]
    ) raises RationalError -> Rational:
        """Return the exact coordinate in a unit of the same dimension.

        Raise overflow only for an unrepresentable reduced result. No
        mutation. O(log(1+M)) word operations for bounded machine terms M.
        A wide fallback can allocate. See docs/affine-units.md.
        """
        comptime assert (
            Self.Dim == Dimension[Self.System, *target]
        ), "incompatible affine dimensions"
        return _coordinate[Self.n, Self.d, Self.o, Self.p, m, e, u, v](x)

    def write_to(self, mut writer: Some[Writer]):
        """Append the tick and coherent origin in O(rank + output bytes)."""
        writer.write(Self.DeltaUnit(), " @ ", Self.Origin())


struct _Point[System: _Basis, n: Int, d: Int, o: Int, p: Int, *powers: Int](
    Comparable, ImplicitlyCopyable, Writable
):
    """One exact affine reading. Access, copy and same-unit order cost O(1)."""

    comptime Unit = _Affine[
        Self.System, Self.n, Self.d, Self.o, Self.p, *Self.powers
    ]
    comptime Dim = Self.Unit.Dim
    comptime Delta = Self.Unit.Delta
    var _reading: Rational

    def __init__(out self, reading: Rational):
        """Store a reading without applying any coordinate change."""
        _ = Self.Unit()
        self._reading = reading

    @implicit
    def __init__[
        a: Int, b: Int, c: Int, e: Int, *other: Int
    ](out self, rhs: _Point[Self.System, a, b, c, e, *other]):
        """Accept equivalent symbolic units only, without rescaling."""
        comptime assert (
            Self.Unit == _Affine[Self.System, a, b, c, e, *other]
        ), "affine point unit mismatch"
        self._reading = rhs._reading

    def value(self) -> Rational:
        """Return a copy of the exact local coordinate."""
        return self._reading

    def to[
        m: Int, e: Int, u: Int, v: Int, *target: Int
    ](
        self, unit: _Affine[Self.System, m, e, u, v, *target]
    ) raises RationalError -> _Point[Self.System, m, e, u, v, *target]:
        """Own the same point in another unit, with the errors and cost of convert.
        """
        return unit.point(Self.Unit().convert(self._reading, unit))

    def __sub__[
        m: Int, e: Int, u: Int, v: Int, *other: Int
    ](
        self, rhs: _Point[Self.System, m, e, u, v, *other]
    ) raises RationalError -> Self.Delta:
        """Return the exact displacement in the left point's linear unit.

        Require equal dimensions. Neither point changes. As for conversion,
        only overflow of the reduced result fails. A wide fallback can
        allocate. See docs/affine-units.md for costs.
        """
        comptime assert (
            Self.Dim == Dimension[Self.System, *other]
        ), "incompatible affine dimensions"
        comptime if Self.Unit == _Affine[Self.System, m, e, u, v, *other]:
            return Self.Delta(self._reading - rhs._reading)
        else:
            try:
                var y = rhs.to(Self.Unit())
                return Self.Delta(self._reading - y._reading)
            except:
                # The right point's coordinate can be unrepresentable
                # even though its displacement from this point fits.
                try:
                    var y = _absolute[
                        m, e, u, v, Self.n, Self.d, Self.o, Self.p
                    ](rhs._reading)
                    return Self.Delta(_narrow(_expand(self._reading) - y))
                except:
                    raise RationalError.overflow

    def _translate[
        subtract: Bool, m: Int, e: Int, *other: Int
    ](
        self, delta: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self:
        comptime assert (
            Self.Dim == Dimension[Self.System, *other]
        ), "incompatible displacement dimensions"
        comptime a = Int128(m) * Int128(Self.d)
        comptime b = Int128(e) * Int128(Self.n)
        try:
            var y = _rescale[a, b](delta.value())
            return Self(self._reading - y if subtract else self._reading + y)
        except:
            try:
                var x = _expand(self._reading)
                var y = (
                    _expand(delta.value())
                    * BigRational(m, e)
                    * BigRational(Self.d, Self.n)
                )
                return Self(_narrow(x - y if subtract else x + y))
            except:
                raise RationalError.overflow

    def __add__[
        m: Int, e: Int, *other: Int
    ](
        self, delta: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self:
        """Translate by a like-dimension displacement. Keep the point unit.

        No mutation. Raise overflow only for an unrepresentable result.
        Same cost and wide fallback as conversion.
        """
        return self._translate[False](delta)

    def __radd__[
        m: Int, e: Int, *other: Int
    ](
        self, delta: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self:
        """As point plus displacement, with the operands reversed."""
        return self._translate[False](delta)

    def __sub__[
        m: Int, e: Int, *other: Int
    ](
        self, delta: _Quantity[Self.System, m, e, *other]
    ) raises RationalError -> Self:
        """As point plus displacement, subtracting without prior negation."""
        return self._translate[True](delta)

    def __eq__(self, other: Self) -> Bool:
        """Compare points expressed in the same unit."""
        return self._reading == other._reading

    def __lt__(self, other: Self) -> Bool:
        """Order points in this coordinate system by their local readings."""
        return self._reading < other._reading

    def write_to(self, mut writer: Some[Writer]):
        """Append the reading and unit in O(rank + output bytes)."""
        writer.write(self._reading, " [", Self.Unit(), "]")
