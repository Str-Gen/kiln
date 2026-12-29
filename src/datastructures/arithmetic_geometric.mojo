"""Arithmetic-geometric means over the nonnegative finite binary64 domain."""

from std.collections import ImmSpan
from std.math import frexp, isfinite, ldexp, sqrt
from ._binary_scale import _rescale
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_values


@inline(.always)
def _agm_step[
    w: SIMDLength, //
](a: SIMD[.float64, w], g: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    # Inputs have been scaled so both expressions stay in range.
    return (a + g) * 0.5, sqrt(a * g)


def _scaled_first(a: Float64, g: Float64) -> Tuple[Float64, Float64, Int]:
    # a >= g > 0. Compute the first iterates in units of 2^(ea-64).
    # Never form g/a, which can underflow even before rescaling.
    var fa = frexp(a)
    var fg = frexp(g)
    var ea = Int(fa[1])
    var gap = ea - Int(fg[1])
    var small = ldexp(fg[0], Int32(-gap)) if gap <= 54 else Float64(0)
    var mid = ldexp(fa[0] + small, Int32(63))
    var product = fa[0] * fg[0]
    if gap % 2:
        product *= 0.5
    var root = ldexp(sqrt(product), Int32(64 - gap // 2))
    return mid, root, ea - 64


def _agm[
    w: Int
](
    x: SIMD[.float64, w], y: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var finite = isfinite(x) & isfinite(y)
    var valid = x.ge(0) & y.ge(0)
    if not (finite & valid).reduce_and():
        for j in range(w):
            if not finite[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if not valid[j]:
                raise SpecialFunctionError.domain(base + j)
    var upper = x.gt(y).select(x, y)
    var lower = x.gt(y).select(y, x)
    var zero = lower.eq(0)
    var fixed = zero | upper.eq(lower)
    var a = fixed.select(V(1), upper)
    var g = fixed.select(V(1), lower)
    comptime high = ldexp(Float64(1), Int32(500))
    comptime low = ldexp(Float64(1), Int32(-500))
    var wide = a.gt(high) | g.lt(low)
    var shifts = SIMD[.int64, w](0)
    if wide.reduce_or():
        for j in range(w):
            if wide[j]:
                var (mid, root, shift) = _scaled_first(a[j], g[j])
                a[j] = mid
                g[j] = root
                shifts[j] = Int64(shift)

    # Freeze converged lanes. The last arithmetic step removes the
    # first-order gap. Twenty updates suffice across all binary64 ratios.
    var active = (a - g).gt(a * 1e-10)
    for _ in range(20):
        if not active.reduce_or():
            break
        var mid, root = _agm_step(a, g)
        a = active.select(mid, a)
        g = active.select(root, g)
        active = (a - g).gt(a * 1e-10)
    if active.reduce_or():
        for j in range(w):
            if active[j]:
                raise SpecialFunctionError.convergence_failure(base + j)
    var result = (a + g) * 0.5
    if wide.reduce_or():
        for j in range(w):
            if wide[j]:
                result[j] = _rescale(result[j], Int(shifts[j]))
    # Preserve the enclosing interval even at finite endpoints.
    result = result.lt(lower).select(lower, result)
    result = result.gt(upper).select(upper, result)
    return zero.select(V(0), result)


def agm(a: Float64, b: Float64) raises SpecialFunctionError -> Float64:
    """Return the arithmetic-geometric mean of finite nonnegative inputs.

    Either zero gives +0. Reject nonfinite or negative inputs. Use at
    most twenty refinement rounds, O(1) time and space for binary64.
    """
    return _agm[1](a, b, 0)


def agm_many[
    width: Int = 1
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply agm to equal-length borrowed spans and return a fresh list.

    Reject unequal lengths before the first invalid pair. Empty inputs
    give an empty list. O(1+n) time and output space, O(1) scratch at
    width 1, 2, 4 or 8.
    """
    if len(a) != len(b):
        raise SpecialFunctionError.length_mismatch()

    def apply(
        x: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {b} -> SIMD[.float64, width]:
        return _agm[width](x, _load_tail[width](b, i), i)

    return _special_values[width](a, apply)
