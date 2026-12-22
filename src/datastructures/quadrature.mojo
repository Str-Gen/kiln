"""Native integration rules. See docs/quadrature.md."""

from std.bit import count_leading_zeros
from std.collections import Array, ImmSpan
from std.math import cos, isfinite
from std.builtin.globals import global_constant
from ._compensated import _Compensated
from std.memory import bitcast


enum QuadratureError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples or integration arithmetic."""

    case length_mismatch
    case nonfinite_input
    case arithmetic_failure
    case nonfinite_evaluation


comptime _Signed = SIMD[DType.int128, 1]
comptime _Unsigned = SIMD[DType.uint128, 1]
comptime _Bins = Array[_Signed, 72]
comptime _MASK = (1 << 60) - 1


struct _Factor(ImplicitlyCopyable):
    # sign * mantissa * 2**(shift-1074), including subnormals and zeros.
    var sign: Int
    var mantissa: UInt64
    var shift: Int

    def __init__(out self, x: Float64) raises QuadratureError:
        if not isfinite(x):
            raise QuadratureError.nonfinite_input
        var bits = bitcast[.uint64](x)
        var exponent = Int((bits >> 52) & 2047)
        self.sign = -1 if bits >> 63 else 1
        self.mantissa = bits & UInt64(0x000FFFFFFFFFFFFF)
        if exponent:
            self.mantissa |= UInt64(1) << 52
        self.shift = max(0, exponent - 1)


def _add_product(mut bins: _Bins, a: _Factor, b: _Factor, orientation: Int):
    # A 106-bit product with up to 59 offset bits spans three bins.
    # Split the high digit from the unshifted product so no bits are lost.
    var sign = _Signed(a.sign * b.sign * orientation)
    var product = _Unsigned(a.mantissa) * _Unsigned(b.mantissa)
    var shift = a.shift + b.shift
    var index = shift // 60
    var offset = shift % 60
    var block = product << _Unsigned(offset)
    bins[index] += sign * _Signed(block & _Unsigned(_MASK))
    bins[index + 1] += sign * _Signed((block >> 60) & _Unsigned(_MASK))
    bins[index + 2] += sign * _Signed(product >> _Unsigned(120 - offset))


def _carry(mut bins: _Bins):
    for i in range(71):
        bins[i + 1] += bins[i] >> 60
        bins[i] &= _Signed(_MASK)


def _round_area(mut bins: _Bins) raises QuadratureError -> Float64:
    # Integers in units of 2**-2149 include the trapezoid's division by two.
    _carry(bins)
    var negative = bins[71] < 0
    if negative:
        for i in range(72):
            bins[i] = -bins[i]
        _carry(bins)
    var top = 71
    while top > 0 and not bins[top]:
        top -= 1
    if not bins[top]:
        return 0
    var last = 60 * top + 63 - Int(count_leading_zeros(UInt64(bins[top])))
    if last > 3172:
        raise QuadratureError.arithmetic_failure
    var shift = max(1075, last - 52)
    var start = shift // 60
    var block = _Unsigned(bins[start]) | (_Unsigned(bins[start + 1]) << 60)
    var q = UInt64(block >> _Unsigned(shift % 60))
    var word = (shift - 1) // 60
    var halfway = UInt64(1) << UInt64((shift - 1) % 60)
    if UInt64(bins[word]) & halfway:
        var sticky = UInt64(bins[word]) & (halfway - 1)
        for i in range(word):
            sticky |= UInt64(bins[i])
        if sticky or (q & 1):
            q += 1
    var magnitude = q + (UInt64(shift - 1075) << 52)
    if magnitude >= UInt64(0x7FF0000000000000):
        raise QuadratureError.arithmetic_failure
    return bitcast[.float64](magnitude | (UInt64(negative) << 63))


def composite_trapezoid(
    x: ImmSpan[Float64, _], values: ImmSpan[Float64, _]
) raises QuadratureError -> Float64:
    """Integrate the polygonal path in the supplied order, rounding once.

    Require equal lengths then finite coordinates, including repeated
    positions. Empty and singleton paths have zero area. Zero-width
    panels contribute zero, descending panels contribute negative width.
    Raise arithmetic_failure if the final rounded result overflows. Exact
    zero gives +0. Borrow either span without mutation or retention.
    O(n+1) worst-case time and constant scratch on the binary64 domain.
    """
    var n = len(x)
    if len(values) != n:
        raise QuadratureError.length_mismatch
    if not n:
        return 0
    var a = _Factor(x[0])
    var b = _Factor(values[0])
    if n == 1:
        return 0
    var bins = _Bins(fill=0)
    # The on-diagonal products telescope. Keep both endpoint terms
    # and add just the two cross products per segment.
    _add_product(bins, a, b, -1)
    for i in range(1, n):
        var c = _Factor(x[i])
        var d = _Factor(values[i])
        _add_product(bins, c, b, 1)
        _add_product(bins, a, d, -1)
        a = c
        b = d
    _add_product(bins, a, b, 1)
    return _round_area(bins)


def _legendre(order: Int, x: Float64) -> Tuple[Float64, Float64]:
    # Bonnet's recurrence and its derivative, starting from P0 and P1.
    var p = Float64(1)
    var q = x
    var u = Float64(0)
    var v = Float64(1)
    for j in range(2, order + 1):
        var m = Float64(j)
        var a = (2 * m - 1) * x
        var next_q = (a * q - (m - 1) * p) / m
        var next_v = ((2 * m - 1) * q + a * v - (m - 1) * u) / m
        p = q
        q = next_q
        u = v
        v = next_v
    return q, v


def _gauss_table[order: Int]() -> Array[Float64, 2 * order]:
    # Instantiate once per order. The upper half holds positive weights.
    var data = Array[Float64, 2 * order](fill=0)
    for i in range((order + 1) // 2):
        var j = order - 1 - i
        var z = Float64(0)
        if i != j:
            z = cos(
                Float64(3.14159265358979323846)
                * (Float64(i) + 0.75)
                / (Float64(order) + 0.5)
            )
            for _ in range(8):
                var (p, dp) = _legendre(order, z)
                z -= p / dp
        var (_, slope) = _legendre(order, z)
        var weight = 2 / ((1 - z) * (1 + z) * slope * slope)
        data[i] = -z
        data[j] = z
        data[order + i] = weight
        data[order + j] = weight
    return data^


def _from_edge(a: Float64, b: Float64, t: Float64) -> Float64:
    # 0 <= t <= 1/2. Keep the product fused even for subnormal widths.
    var gap = b - a
    if not isfinite(gap):
        return (b / 2 - a / 2).fma(2 * t, a)
    return gap.fma(t, a)


def _mean_area(
    a: Float64, b: Float64, mean: Float64, peak: Float64
) raises QuadratureError -> Float64:
    # Multiply the dimensionless mean by the larger scale first so the
    # smaller scale cannot cause avoidable intermediate underflow.
    var width = b - a
    var overflow = not isfinite(width)
    if overflow:
        width = b / 2 - a / 2
    var result = (mean * max(width, peak)) * min(width, peak)
    if overflow:
        result *= 2
    if not isfinite(result):
        raise QuadratureError.arithmetic_failure
    return result


def gauss_legendre[
    order: Int
](
    f: Some[def(Float64) -> Float64], a: Float64, b: Float64
) raises QuadratureError -> Float64:
    """Apply the fixed Gauss-Legendre rule of order 1 through 16.

    Check finite endpoints before calling f. Equal bounds give zero
    without calls. Otherwise sample in ascending coordinate order exactly
    order times and negate for reversed bounds. Rounding may repeat points
    or reach endpoints. Stop at the first nonfinite evaluation. Reject
    final overflow as arithmetic_failure. No error estimate is implied.
    The callback is not retained and its effects are never rolled back.
    O(order) work plus calls, O(order) stack and read-only coefficients.
    """
    comptime assert (
        order >= 1 and order <= 16
    ), "Gauss-Legendre order must be in 1...16"
    if not isfinite(a) or not isfinite(b):
        raise QuadratureError.nonfinite_input
    if a == b:
        return 0
    var lo = min(a, b)
    var hi = max(a, b)
    comptime table = _gauss_table[order]()
    ref nodes = global_constant[table]()
    var values = Array[Float64, order](fill=0)
    var peak = Float64(0)
    for i in range(order):
        var z = nodes[i]
        var t = (1 - abs(z)) / 2
        var x = _from_edge(lo, hi, t) if z <= 0 else _from_edge(hi, lo, t)
        var y = f(x)
        if not isfinite(y):
            raise QuadratureError.nonfinite_evaluation
        peak = max(peak, abs(y))
        values[i] = y
    if peak == 0:
        return 0
    var total = _Compensated()
    var weight = _Compensated()
    for i in range(order):
        var w = nodes[order + i]
        total.add((values[i] / peak) * w)
        weight.add(w)
    var mean = max(Float64(-1), min(Float64(1), total.value() / weight.value()))
    var result = _mean_area(lo, hi, mean, peak)
    return -result if a > b else result
