"""Nested double-exponential quadrature on the whole real line."""

from std.builtin.globals import global_constant
from std.math import cosh, iota, isfinite, ldexp, sinh
from .quadrature import (
    QuadratureError,
    QuadratureResult,
    QuadratureStatus,
    _DEState,
    _power_tail,
    _validate_de,
)
from ._real_samples import SIMDRealFunction as SIMDIntegrand
from ._quadrature_samples import (
    _scalar_samples,
    _vector_samples,
    _WeightedBlocks,
)


def _factors[
    width: Int
](t: SIMD[.float64, width]) -> Tuple[
    SIMD[.float64, width], SIMD[.float64, width]
]:
    var half_pi = Float64(1.5707963267948966)
    var u = sinh(t) * half_pi
    return sinh(u), (cosh(t) * half_pi) * cosh(u)


comptime _CACHE_LEVEL = 8
comptime _PAIRS = (6 << _CACHE_LEVEL) + 1


def _coefficients() -> Array[Float64, 2 * _PAIRS]:
    var a = Array[Float64, 2 * _PAIRS](fill=0)
    for i in range(_PAIRS):
        var (x, weight) = _factors[1](Float64(i) / Float64(1 << _CACHE_LEVEL))
        a[2 * i] = x
        a[2 * i + 1] = weight
    return a^


def _nodes[
    width: Int
](k: Int, level: Int, h: Float64, count: Int) -> Tuple[
    SIMD[.float64, width], SIMD[.float64, width]
]:
    if level <= _CACHE_LEVEL:
        comptime table = _coefficients()
        ref a = global_constant[table]()
        var delta = SIMD[.float64, width](0)
        var weights = SIMD[.float64, width](0)
        comptime if width > 1:
            if count == width:
                var stride = 1 if level == 0 else 2
                var j = iota[.int, width](Int(0)) * stride + k
                var key = abs(j) << (_CACHE_LEVEL + 1 - level)
                # SAFETY: every lane is a live grid point. Thus
                # |j| <= 6 << level and key+1 < 2 * _PAIRS.
                var ptr = a.unsafe_ptr()
                var x = ptr.unsafe_gather[width=width](key)
                var w = ptr.unsafe_gather[width=width](key + 1)
                return j.lt(0).select(-x, x), w
        for i in range(count):
            var j = k + (i if level == 0 else 2 * i)
            var key = abs(j) << (_CACHE_LEVEL + 1 - level)
            delta[i] = -a[key] if j < 0 else a[key]
            weights[i] = a[key + 1]
        return delta, weights
    var t = (iota[.float64, width](Float64(0)) * 2 + Float64(k)) * h
    return _factors[width](t)


def _whole[
    width: Int
](
    fill: Some[def(mut Array[Float64, width], Int) raises QuadratureError],
    center: Float64,
    scale: Float64,
    absolute: Float64,
    relative: Float64,
    budget: Int,
) raises QuadratureError -> QuadratureResult:
    if not isfinite(center):
        raise QuadratureError.nonfinite_input
    if not isfinite(scale) or scale <= 0:
        raise QuadratureError.invalid_scale
    _validate_de(absolute, relative, budget)
    var state = _DEState(scale)
    var inner = Array[Float64, 2](fill=0)
    var values = Array[Float64, width](fill=0)
    for level in range(18):
        if state.result.evaluations == budget:
            break
        var h = ldexp(Float64(1), Int32(-level))
        var step = scale * h
        if center + step == center or center - step == center:
            state.result.status = QuadratureStatus.resolution_limit
            break
        var limit = 6 << level
        var stride = 1 if level == 0 else 2
        var k = -limit + stride - 1
        var blocks = _WeightedBlocks[width]()
        while k <= limit:
            var count = min(
                width,
                min(
                    budget - state.result.evaluations, (limit - k) // stride + 1
                ),
            )
            if count == 0:
                return state.result
            var (delta, weights) = _nodes[width](k, level, h, count)
            var distance = abs(delta) * scale
            var x = delta.fma(
                SIMD[.float64, width](scale), SIMD[.float64, width](center)
            )
            if level > 0 and count == width:
                # The endpoints at level zero already established both
                # tail indicators. Later levels add only interior points.
                if not (isfinite(distance) & isfinite(x)).reduce_and():
                    raise QuadratureError.arithmetic_failure
                # SAFETY: store and reload exactly width live values.
                values.unsafe_ptr().unsafe_store[width=width, alignment=8](0, x)
                fill(values, width)
                var y = values.unsafe_ptr().unsafe_load[
                    width=width, alignment=8
                ](0)
                blocks.add(state.total, y, weights)
                state.result.evaluations += width
                k += 2 * width
                continue
            for i in range(count):
                if not isfinite(distance[i]) or not isfinite(x[i]):
                    raise QuadratureError.arithmetic_failure
                values[i] = x[i]
            fill(values, count)
            for i in range(count):
                var side = Int(k > 0)
                state.add(
                    values[i],
                    weights[i],
                    distance[i],
                    side,
                    Float64(abs(k)) * h,
                )
                if level == 0 and abs(k) == 5:
                    inner[side] = 4 * (abs(values[i]) * distance[i])
                k += stride
        blocks.flush(state.total)
        if level == 0:
            for i in range(2):
                state.tail[i] = _power_tail(state.tail[i], inner[i])
        if state.finish(absolute, relative):
            break
    return state.result


def sinh_sinh(
    f: Some[def(Float64) -> Float64],
    *,
    center: Float64 = 0,
    scale: Float64 = 1,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> QuadratureResult:
    """Integrate f over the real line with nested double-exponential grids.

    Require finite center, finite positive scale, finite nonnegative
    tolerances (at least one positive, relative at most one) and a
    nonnegative evaluation limit. Each grid visits only new nodes,
    left to right. Borrow f without retaining it or undoing effects.
    Reject nonfinite samples and arithmetic overflow. Return the last
    complete estimate on exhaustion (zero before the first grid).
    Check status before use. Tail and error estimates are heuristic.
    O(evaluations) work up to 1572865 nodes and O(1) scratch.
    """

    def fill(mut x: Array[Float64, 1], count: Int) raises QuadratureError {f}:
        _scalar_samples(f, x, count)

    return _whole[1](
        fill,
        center,
        scale,
        absolute_tolerance,
        relative_tolerance,
        max_evaluations,
    )


def sinh_sinh[
    width: Int = 1
](
    f: Some[SIMDIntegrand],
    *,
    center: Float64 = 0,
    scale: Float64 = 1,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> QuadratureResult:
    """As the scalar rule, evaluating 1, 2, 4 or 8 points at a time.

    Use scalar tails and O(width) scratch. Stop at a nonfinite group.
    """

    def fill(
        mut x: Array[Float64, width], count: Int
    ) raises QuadratureError {f}:
        _vector_samples[width, width](f, x, count)

    return _whole[width](
        fill,
        center,
        scale,
        absolute_tolerance,
        relative_tolerance,
        max_evaluations,
    )
