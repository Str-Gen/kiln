"""Exact affine points and displacements. See docs/affine-units.md."""

from .dimension_system import _Basis, _DimensionType, Dimension
from .exact_unit import _Unit, _component
from .rational import Rational
from .static_ratio import StaticRatio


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

    def __eq__(self, other: Self) -> Bool:
        """Compare points expressed in the same unit."""
        return self._reading == other._reading

    def __lt__(self, other: Self) -> Bool:
        """Order points in this coordinate system by their local readings."""
        return self._reading < other._reading

    def write_to(self, mut writer: Some[Writer]):
        """Append the reading and unit in O(rank + output bytes)."""
        writer.write(self._reading, " [", Self.Unit(), "]")
