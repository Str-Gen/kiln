"""Rational scale factors and exact conversion in typed dimension systems."""

from std.bit import count_trailing_zeros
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


def _rescale_counts[
    a: Int128, b: Int128, width: Int
](values: ImmSpan[Int64, _], output: MutSpan[Int64, _]) raises UnitCountError:
    comptime assert width in (1, 2, 4, 8, 16), "invalid unit count width"
    if len(values) != len(output):
        raise UnitCountError.length_mismatch()
    var src = values.unsafe_ptr()
    var dst = output.unsafe_ptr()
    comptime maximum = Int128(Int64.max)
    comptime for checking in [True, False]:
        comptime if checking and a == 1 and b == 1:
            continue
        var i = 0
        comptime for w in [width, 1]:
            comptime V = SIMD[.uint64, w]
            while len(values) - i >= w:
                # SAFETY: equal lengths and w complete elements remain.
                var x = src.unsafe_load[width=w](i)
                var sign = x.lt(0)
                var bits = x.cast[.uint64]()
                var mag = sign.select(V(0) - bits, bits)
                var q = V(0)
                comptime if b <= maximum + 1:
                    q = mag // V(UInt64(b))
                comptime if checking:
                    var inexact = mag.ne(0)
                    comptime if b <= maximum + 1:
                        inexact = (q * V(UInt64(b))).ne(mag)
                    var limit = sign.select(
                        V(UInt64((maximum + 1) // a)), V(UInt64(maximum // a))
                    )
                    var failed = inexact | q.gt(limit)
                    if failed.reduce_or():
                        var first = Int(
                            count_trailing_zeros(_lane_mask(failed))
                        )
                        if inexact[first]:
                            raise UnitCountError.inexact(i + first)
                        raise UnitCountError.overflow(i + first)
                else:
                    # Only zero can survive an overwide factor. The
                    # validated magnitude fits even for the signed minimum.
                    var scaled = V(0)
                    comptime if a <= maximum + 1:
                        scaled = q * V(UInt64(a))
                    var result = sign.select(V(0) - scaled, scaled)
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
