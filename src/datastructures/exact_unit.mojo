"""Rational scale factors and exact conversion in typed dimension systems."""

from .dimension_system import _Basis, _DimensionType, Dimension
from .rational import Rational, RationalError
from .static_ratio import StaticRatio, _gcd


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

    def write_to(self, mut writer: Some[Writer]):
        """Append any nonunit scale, then the dimension in system order."""
        comptime if Self.n != Self.d:
            writer.write(Self.Scale(), " ")
        writer.write(Self.Dim())
