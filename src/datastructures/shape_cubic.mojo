"""Monotone and modified Akima cubic slope estimation on nonuniform knots."""

from std.collections import ImmSpan
from std.math import frexp, isfinite
from std.sys import simd_width_of
from .interpolation import (
    CubicHermite,
    CubicSlopeRule,
    InterpolationError,
    _secant,
    _restore_scale,
)


def _secants[
    width: Int
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises InterpolationError -> List[Float64]:
    comptime assert width in (1, 2, 4, 8), "slope width must be 1, 2, 4 or 8"
    var n = len(x) - 1
    var d = List[Float64](length=n, fill=0)
    var i = 0
    comptime if width > 1:
        var xs = x.unsafe_ptr()
        var ys = y.unsafe_ptr()
        var out = d.unsafe_ptr()
        while n - i >= width:
            # SAFETY: n intervals have n+1 validated samples. Each
            # shifted read and the destination group are fully live.
            var h = xs.unsafe_load[width=width](i + 1) - xs.unsafe_load[
                width=width
            ](i)
            var dy = ys.unsafe_load[width=width](i + 1) - ys.unsafe_load[
                width=width
            ](i)
            var slopes = dy / h
            if (isfinite(slopes) & (slopes.ne(0) | dy.eq(0))).reduce_and():
                out.unsafe_store[width=width](i, slopes)
            else:
                # A finite secant can have an overflowing numerator.
                for j in range(i, i + width):
                    d[j] = _secant(y[j], y[j + 1], x[j + 1] - x[j])
            i += width
    while i < n:
        d[i] = _secant(y[i], y[i + 1], x[i + 1] - x[i])
        i += 1
    return d^


def _overrides(
    mut slopes: List[Float64], left: Optional[Float64], right: Optional[Float64]
) raises InterpolationError:
    if case .some(x) = left:
        if not isfinite(x):
            raise InterpolationError.nonfinite_data
        slopes[0] = x
    if case .some(y) = right:
        if not isfinite(y):
            raise InterpolationError.nonfinite_data
        slopes[len(slopes) - 1] = y


@inline(.always)
def _harmonic[
    width: SIMDLength
](
    prev: SIMD[.float64, width],
    following: SIMD[.float64, width],
    left: SIMD[.float64, width],
    right: SIMD[.float64, width],
) -> SIMD[.float64, width]:
    comptime V = SIMD[.float64, width]
    var active = (prev.gt(0) & following.gt(0)) | (prev.lt(0) & following.lt(0))
    # Normalize spacings before doubling. Factor the smaller secant
    # out of the denominator so tiny and huge secants can coexist.
    var scale = left.gt(right).select(left, right)
    var a = left / scale
    var b = right / scale
    var w1 = a + 2 * b
    var w2 = 2 * a + b
    var p = abs(prev)
    var q = abs(following)
    var first = p.le(q)
    var low = first.select(p, q)
    var high = first.select(q, p)
    var ratio = low / active.select(high, V(1))
    var denom = first.select(w1, w2) + first.select(w2, w1) * ratio
    var mag = low * ((w1 + w2) / denom)
    mag = mag.gt(high).select(high, mag)
    return active.select(prev.lt(0).select(-mag, mag), V(0))


@fieldwise_init
struct _Pchip[width: Int](CubicSlopeRule):
    var left: Optional[Float64]
    var right: Optional[Float64]

    def slopes(
        self, x: ImmSpan[Float64, _], values: ImmSpan[Float64, _]
    ) raises InterpolationError -> List[Float64]:
        comptime w = Self.width
        var d = _secants[w](x, values)
        var n = len(x)
        var out = List[Float64](length=n, fill=0)
        out[0] = d[0]
        out[n - 1] = d[n - 2]
        var i = 1
        comptime if w > 1:
            var xs = x.unsafe_ptr()
            var ds = d.unsafe_ptr()
            var dest = out.unsafe_ptr()
            while n - 1 - i >= w:
                # SAFETY: these lanes are interior knots, so both
                # neighboring knots and the two secants exist.
                var mid = xs.unsafe_load[width=w](i)
                var a = mid - xs.unsafe_load[width=w](i - 1)
                var b = xs.unsafe_load[width=w](i + 1) - mid
                var slopes = _harmonic(
                    ds.unsafe_load[width=w](i - 1),
                    ds.unsafe_load[width=w](i),
                    a,
                    b,
                )
                dest.unsafe_store[width=w](i, slopes)
                i += w
        while i < n - 1:
            out[i] = _harmonic(d[i - 1], d[i], x[i] - x[i - 1], x[i + 1] - x[i])
            i += 1
        _overrides(out, self.left, self.right)
        return out^


def pchip[
    width: Int = simd_width_of[Float64]()
](
    x: ImmSpan[Float64, _],
    values: ImmSpan[Float64, _],
    *,
    left_slope: Optional[Float64] = None,
    right_slope: Optional[Float64] = None,
) raises InterpolationError -> CubicHermite:
    """Fit a shape-preserving cubic with weighted harmonic interior slopes.

    Copy equal-length finite samples at two or more strictly increasing
    knots with finite spacings. Reject a secant that overflows or rounds
    a nonzero change to zero. Endpoints default to one-sided secants.
    Finite overrides may break monotonicity on the affected interval.
    Borrow without mutation. O(n) work and retained and temporary space.
    Width is 1, 2, 4 or 8. See CubicHermite for query bounds and errors.
    """
    return CubicHermite(x, values, rule=_Pchip[width](left_slope, right_slope))


@inline(.always)
def _weighted[
    width: SIMDLength
](
    a: SIMD[.float64, width],
    b: SIMD[.float64, width],
    c: SIMD[.float64, width],
    d: SIMD[.float64, width],
) -> SIMD[.float64, width]:
    # Arguments are bounded. The opposite pair determines
    # the influence of each of the two central secants.
    comptime V = SIMD[.float64, width]
    var wb = abs(d - c) + abs(d + c) * 0.5
    var wc = abs(b - a) + abs(b + a) * 0.5
    var weight = wb + wc
    var result = (wb * b + wc * c) / weight.eq(0).select(V(1), weight)
    # Round back to the convex hull, including exact affine data.
    var lo = b.lt(c).select(b, c)
    var hi = b.lt(c).select(c, b)
    return result.lt(lo).select(lo, result.gt(hi).select(hi, result))


def _scaled_term(
    value: Float64,
    factor: Float64,
    scale: Float64,
    weight: Float64,
) raises InterpolationError -> Float64:
    # Form value * (factor/scale) * weight. The ratio may underflow
    # even when the final contribution is an ordinary finite number.
    var x = frexp(value)
    var a = frexp(factor)
    var b = frexp(scale)
    return _restore_scale(
        x[0] * a[0] / b[0] * weight, Int(x[1]) + Int(a[1]) - Int(b[1])
    )


def _balanced(
    b: Float64,
    c: Float64,
    l: Float64,
    r: Float64,
    wl: Float64,
    wr: Float64,
) raises InterpolationError -> Float64:
    # Pair weights are l*wl and r*wr. Each normalized weight is O(1).
    # If one pair is zero, the opposite coefficient vanishes as well.
    if l == 0 or r == 0:
        return 0
    var top = max(l, r)
    var denom = wl * (l / top) + wr * (r / top)
    var left = _scaled_term(b, r, top, wr / denom)
    var right = _scaled_term(c, l, top, wl / denom)
    return max(min(b, c), min(max(b, c), left + right))


def _weight(a: Float64, b: Float64) -> Float64:
    return abs(a - b) + abs(a + b) * 0.5


def _extreme[width: SIMDLength](x: SIMD[.float64, width]) -> SIMD[.bool, width]:
    var a = abs(x)
    return a.gt(1e140) | (a.lt(1e-140) & a.ne(0))


def _middle[
    width: SIMDLength
](
    a: SIMD[.float64, width],
    b: SIMD[.float64, width],
    c: SIMD[.float64, width],
    d: SIMD[.float64, width],
) raises InterpolationError -> SIMD[.float64, width]:
    # The common range leaves ample room for sums and products.
    var wide = _extreme(a) | _extreme(b) | _extreme(c) | _extreme(d)
    if not wide.reduce_or():
        return _weighted(a, b, c, d)
    var out = SIMD[.float64, width](0)
    for i in range(width):
        if not wide[i]:
            out[i] = _weighted(a[i], b[i], c[i], d[i])
            continue
        var l = max(abs(a[i]), abs(b[i]))
        var r = max(abs(c[i]), abs(d[i]))
        if l and r:
            out[i] = _balanced(
                b[i],
                c[i],
                l,
                r,
                _weight(a[i] / l, b[i] / l),
                _weight(c[i] / r, d[i] / r),
            )
    return out


def _edge_pair(
    a: Float64, b: Float64, c: Float64, short: Bool
) raises InterpolationError -> Tuple[Float64, Float64]:
    # The endpoint depends only on the first two secants. Normalize
    # before extrapolating since unscaled ghost values can overflow.
    var l = max(abs(a), abs(b))
    if l == 0:
        return (0.0, 0.0)
    var first = a / l
    var next = b / l
    var prev = 2 * first - next
    var far = 2 * prev - first
    var slope = _weighted(far, prev, first, next) * l
    if short:
        return (slope, _weighted(prev, first, next, 2 * next - first) * l)
    var r = max(abs(b), abs(c))
    if r == 0:
        return (slope, 0.0)
    return (
        slope,
        _balanced(a, b, l, r, _weight(prev, first), _weight(b / r, c / r)),
    )


@fieldwise_init
struct _Makima[width: Int](CubicSlopeRule):
    var left: Optional[Float64]
    var right: Optional[Float64]

    def slopes(
        self, x: ImmSpan[Float64, _], values: ImmSpan[Float64, _]
    ) raises InterpolationError -> List[Float64]:
        comptime w = Self.width
        var d = _secants[w](x, values)
        var n = len(x)
        var out = List[Float64](length=n, fill=d[0])
        if n > 2:
            var lhs = _edge_pair(d[0], d[1], d[min(2, n - 2)], n == 3)
            var rhs = _edge_pair(d[n - 2], d[n - 3], d[max(0, n - 4)], n == 3)
            out[0] = lhs[0]
            out[1] = lhs[1]
            if n > 3:
                out[n - 2] = rhs[1]
            out[n - 1] = rhs[0]
        var i = 2
        comptime if w > 1:
            var ds = d.unsafe_ptr()
            var dest = out.unsafe_ptr()
            while n - 2 - i >= w:
                # SAFETY: for each knot k from i to i+w-1 the secants
                # k-2 through k+1 lie in [0,n-1). The output is disjoint.
                var mid = _middle(
                    ds.unsafe_load[width=w](i - 2),
                    ds.unsafe_load[width=w](i - 1),
                    ds.unsafe_load[width=w](i),
                    ds.unsafe_load[width=w](i + 1),
                )
                dest.unsafe_store[width=w](i, mid)
                i += w
        while i < n - 2:
            out[i] = _middle(d[i - 2], d[i - 1], d[i], d[i + 1])
            i += 1
        _overrides(out, self.left, self.right)
        if not isfinite(out[0]) or not isfinite(out[n - 1]):
            raise InterpolationError.arithmetic_failure
        return out^


def makima[
    width: Int = simd_width_of[Float64]()
](
    x: ImmSpan[Float64, _],
    values: ImmSpan[Float64, _],
    *,
    left_slope: Optional[Float64] = None,
    right_slope: Optional[Float64] = None,
) raises InterpolationError -> CubicHermite:
    """Fit a modified Akima cubic with local four-secant stencils.

    Copy equal-length finite samples at two or more strictly increasing
    knots with finite spacings. Reject a secant that overflows or rounds
    a nonzero change to zero. Use linear secant extrapolation at either
    end, or a single slope for two points. Finite overrides replace the
    endpoint tangents. Overshoot is possible. Borrow without mutation.
    O(n) work and retained and temporary space. Width is 1, 2, 4 or 8.
    See CubicHermite for query bounds and errors.
    """
    return CubicHermite(x, values, rule=_Makima[width](left_slope, right_slope))
