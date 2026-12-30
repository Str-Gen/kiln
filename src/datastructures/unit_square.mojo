"""Nested, endpoint-free Fejér cubature on the unit square."""
from std.builtin.globals import global_constant
from std.math import inf, isfinite, pi, sin
from ._compensated import _Compensated
from ._exact_products import _Bins, _Factor, _add_product, _round_products
from .quadrature import (
    QuadratureError,
    QuadratureResult,
    QuadratureStatus,
    _validate_de,
)


trait SIMDSquareIntegrand:
    """Evaluate independent points of (0,1)^2 without side effects.

    Support width one for scalar tails. Each result depends only on
    the two inputs in its own lane, with the same function at every width.
    """

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width], y: SIMD[.float64, width]) -> SIMD[
        .float64, width
    ]:
        ...


def _square_table() -> Array[Float64, 512]:
    # Fejér II weights from the discrete sine transform on interior
    # angles. Store one quadrant of a period, then reflect exactly.
    var sine = Array[Float64, 256](fill=0)
    for i in range(1, 65):
        var s = sin(pi * Float64(i) / 128)
        sine[i] = s
        sine[128 - i] = s
        sine[128 + i] = -s
        sine[256 - i] = -s
    var data = Array[Float64, 512](fill=0)
    for level in range(1, 8):
        var n = 1 << level
        for j in range(1, n // 2 + 1):
            var angle = j * (128 // n)
            var half = sin(pi * Float64(angle) / 256)
            var x = Float64(0.5) if 2 * j == n else half * half
            var sum = Float64(0)
            for k in range(1, n, 2):
                sum += sine[(k * angle) % 256] / Float64(k)
            var w = (2 * sine[angle] / Float64(n)) * sum
            data[2 * n + j - 1] = x
            data[3 * n - j - 1] = 1 - x
            data[3 * n + j - 1] = w
            data[4 * n - j - 1] = w
    return data^


def _enlarge(mut cache: List[Float64], side: Int):
    # Old index i is now 2*i+1 on either axis. Each target is strictly
    # greater than its source, so backwards relocation preserves values.
    var old = side // 2
    cache.resize(side * side, fill=0)
    for i in range(old - 1, -1, -1):
        for j in range(old - 1, -1, -1):
            cache[(2 * i + 1) * side + 2 * j + 1] = cache[i * old + j]


def _square_estimate(
    cache: List[Float64], side: Int
) -> Tuple[Float64, Float64]:
    comptime table = _square_table()
    ref data = global_constant[table]()
    var start = 3 * (side + 1)
    var lo = cache[0]
    var hi = cache[0]
    var mass = _Compensated()
    var total = _Bins(fill=0)
    for i in range(side):
        for j in range(side):
            var y = cache[i * side + j]
            lo = min(lo, y)
            hi = max(hi, y)
            var w = data[start + i] * data[start + j]
            mass.add(w)
            _add_product(total, _Factor(y), _Factor(w), 1)
    var peak = max(abs(lo), abs(hi))
    if lo == hi:
        return lo, peak
    var weight = mass.value()
    # Only the unnormalized sum can overflow. In that case the
    # convex hull clips the rounded quotient to a finite endpoint.
    var mean = _round_products(total) / weight
    return min(hi, max(lo, mean)), peak


def _square[
    width: Int
](
    scalar: Some[def(Float64, Float64) -> Float64],
    group: Some[
        def(
            SIMD[.float64, width], SIMD[.float64, width]
        ) -> SIMD[.float64, width]
    ],
    absolute: Float64,
    relative: Float64,
    budget: Int,
    levels: Int,
) raises QuadratureError -> QuadratureResult:
    comptime assert width in (1, 2, 4, 8), "invalid square integration width"
    _validate_de(absolute, relative, budget)
    if levels < 1 or levels > 7:
        raise QuadratureError.invalid_budget
    var answer = QuadratureResult(
        0, inf[.float64](), 0, 0, QuadratureStatus.exhausted
    )
    var cache = List[Float64]()
    var previous_small = False
    comptime table = _square_table()
    ref data = global_constant[table]()
    for level in range(1, levels + 1):
        var side = (1 << level) - 1
        if side * side > budget:
            break
        _enlarge(cache, side)
        var start = 2 * (side + 1)
        for i in range(side):
            var x = data[start + i]
            # Old rows need only their even-indexed columns filled.
            var step = 1 + (i & 1)
            var j = 0
            comptime if width > 1:
                comptime V = SIMD[.float64, width]
                while j + (width - 1) * step < side:
                    var y = V(0)
                    comptime for lane in range(width):
                        y[lane] = data[start + j + lane * step]
                    var z = group(V(x), y)
                    if not isfinite(z).reduce_and():
                        raise QuadratureError.nonfinite_evaluation
                    comptime for lane in range(width):
                        cache[i * side + j + lane * step] = z[lane]
                    j += width * step
            while j < side:
                var z = scalar(x, data[start + j])
                if not isfinite(z):
                    raise QuadratureError.nonfinite_evaluation
                cache[i * side + j] = z
                j += step
        var value, peak = _square_estimate(cache, side)
        var change = abs(value - answer.value)
        answer.value = value
        answer.evaluations = side * side
        answer.levels = level
        if level == 1:
            continue
        var floor = peak * Float64(1.7763568394002505e-15)
        var target = max(absolute, relative * abs(value))
        answer.error_estimate = max(change, floor)
        var small = answer.error_estimate <= target
        if small and previous_small:
            answer.status = QuadratureStatus.converged
            if peak == 0:
                answer.status = QuadratureStatus.sampled_zero
                answer.error_estimate = inf[.float64]()
            break
        previous_small = small
        if level == 7 and floor > target:
            answer.status = QuadratureStatus.resolution_limit
    return answer


def integrate_unit_square(
    f: Some[def(Float64, Float64) -> Float64],
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 16129,
    max_levels: Int = 7,
) raises QuadratureError -> QuadratureResult:
    """Approximate the integral of a bounded real function on [0,1]^2.

    Use 1 through 7 nested interior levels and a nonnegative call cap.
    Tolerances are finite and nonnegative, at least one positive and
    relative at most one. Visit new nodes in ascending x then y order
    at each level. Never retain f or undo effects. Reject the first
    nonfinite value. Start only affordable complete levels. Zero budget
    returns exhausted, value zero and infinite error without calls.

    O(1+N) work and space for N calls plus the calls themselves.
    Convergence is heuristic. See docs/alternative-quadrature.md.
    """
    return _square[1](
        f,
        f,
        absolute_tolerance,
        relative_tolerance,
        max_evaluations,
        max_levels,
    )


def integrate_unit_square[
    width: Int = 1
](
    f: Some[SIMDSquareIntegrand],
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 16129,
    max_levels: Int = 7,
) raises QuadratureError -> QuadratureResult:
    """Same rule and budgets, grouping 1, 2, 4 or 8 new points per call.

    No padded evaluations. Use width one on tails and stop at the first
    nonfinite group. Count evaluated points, not calls to evaluate.
    """

    def single(x: Float64, y: Float64) {f} -> Float64:
        return f.evaluate[1](x, y)

    def many(
        x: SIMD[.float64, width], y: SIMD[.float64, width]
    ) {f} -> SIMD[.float64, width]:
        return f.evaluate[width](x, y)

    return _square[width](
        single,
        many,
        absolute_tolerance,
        relative_tolerance,
        max_evaluations,
        max_levels,
    )
