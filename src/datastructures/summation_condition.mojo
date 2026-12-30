"""Exact binary64 running totals and their relative condition number."""

from std.collections import Array, ImmSpan
from std.math import inf, isfinite, nan
from ._exact_products import _Factor, _MASK, _magnitude, _round_bins
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_width
from .big_integer import BigInt
from .big_rational import _ratio_to_float64


# A binary64 input needs 2098 bits in units of 2^-1074. Another 63
# cover the term count. The last digit has room for sign and carry.
comptime _Digits = Array[Int128, 37]


@inline(.always)
def _accumulate(mut bins: _Digits, f: _Factor) -> Tuple[Int, Int128, Int128]:
    # Add a signed term and expose both pieces for an optional L1 sum.
    var i = f.shift // 60
    var block = UInt128(f.mantissa) << UInt128(f.shift % 60)
    var lo = Int128(block & UInt128(_MASK))
    var hi = Int128(block >> 60)
    bins[i] += Int128(f.sign) * lo
    bins[i + 1] += Int128(f.sign) * hi
    return i, lo, hi


def _integer[n: Int](bins: Array[Int128, n], lo: Int, hi: Int) -> BigInt:
    # Pack normalized magnitude digits into little-endian 32-bit words.
    var words = List[UInt32](capacity=(60 * (hi - lo + 1) + 31) // 32)
    var pending = UInt128(0)
    var bits = 0
    for i in range(lo, hi + 1):
        pending |= UInt128(bins[i]) << UInt128(bits)
        bits += 60
        while bits >= 32:
            words.append(UInt32(pending))
            pending >>= 32
            bits -= 32
    if bits:
        words.append(UInt32(pending))
    return BigInt(_words=words^, negative=False)


struct SummationCondition(Copyable, Movable, Sized):
    """Own exact signed and absolute sums for at most Int.max finite terms.

    No input is retained. Reads do not mutate the accumulator. Merges
    are exact and independent of grouping. All failures are atomic.
    See docs/conditioning.md for bounds and exceptional results.
    """

    var _total: _Digits
    var _norm: _Digits
    var _count: Int

    def __init__(out self):
        """Start empty with zero totals in O(1) time and space."""
        self._total = _Digits(fill=0)
        self._norm = _Digits(fill=0)
        self._count = 0

    def __len__(self) -> Int:
        """Return the number of inputs including zeros in O(1) time."""
        return self._count

    def _add(mut self, x: Float64):
        var i, lo, hi = _accumulate(self._total, _Factor(x))
        self._norm[i] += lo
        self._norm[i + 1] += hi

    def _capacity(self, count: Int) raises SpecialFunctionError:
        if count > Int.max - self._count:
            raise SpecialFunctionError.overflow(Int.max - self._count)

    def push(mut self, x: Float64) raises SpecialFunctionError:
        """Add one term in O(1), rejecting a full state then nonfinite x."""
        self._capacity(1)
        if not isfinite(x):
            raise SpecialFunctionError.nonfinite_argument(0)
        self._add(x)
        self._count += 1

    def extend[
        width: Int = 1
    ](mut self, xs: ImmSpan[Float64, _]) raises SpecialFunctionError:
        """Add a borrowed span in O(1+n) time and O(1) scratch.

        Reject count overflow before the first nonfinite input index.
        Empty spans have no effect. Use width 1, 2, 4 or 8.
        """
        self._capacity(len(xs))
        if not xs:
            return
        _special_width[width]()
        var next = self.copy()
        for i in range(0, len(xs), width):
            var x = _load_tail[width](xs, i)
            var finite = isfinite(x)
            if not finite.reduce_and():
                for j in range(width):
                    if not finite[j]:
                        raise SpecialFunctionError.nonfinite_argument(i + j)
            for j in range(min(width, len(xs) - i)):
                next._add(x[j])
        next._count += len(xs)
        self = next^

    def merge(mut self, other: Self) raises SpecialFunctionError:
        """Append a borrowed state in O(1). Reject combined count overflow.

        Empty states are identities. Pass a copy to double the state.
        """
        self._capacity(len(other))
        for i in range(37):
            self._total[i] += other._total[i]
            self._norm[i] += other._norm[i]
        self._count += len(other)

    def sum(self) -> Float64:
        """Round the exact sum once in O(1). Zero is +0, overflow signed inf."""
        var digits = self._total.copy()
        return _round_bins[0](digits)

    def l1_norm(self) -> Float64:
        """Round the exact sum of magnitudes once in O(1), +0 through +inf."""
        var digits = self._norm.copy()
        return _round_bins[0](digits)

    def condition_number(self) -> Float64:
        """Round sum(abs(x))/abs(sum(x)) once with bounded integer scratch.

        Return NaN for empty or all-zero input, +inf for exact nontrivial
        cancellation or overflow. O(1) worst-case for binary64 and Int counts.
        """
        var a = self._norm.copy()
        var b = self._total.copy()
        var (_, high_a) = _magnitude(a)
        var (_, high_b) = _magnitude(b)
        if not a[high_a]:
            return nan[.float64]()
        if not b[high_b]:
            return inf[.float64]()
        if a == b:
            return 1
        # Divide away the common low zero digits before packing.
        var lo = 0
        while not a[lo] and not b[lo]:
            lo += 1
        return _ratio_to_float64(
            _integer(a, lo, high_a), _integer(b, lo, high_b)
        )
