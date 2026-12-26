"""Reusable Ooura-Mori grids for oscillatory half-line quadrature."""

from std.math import (
    exp,
    expm1,
    frexp,
    inf,
    iota,
    isfinite,
    log1p,
    pi,
    round,
    sin,
    sqrt,
)
from std.sys import simd_width_of
from .quadrature import (
    QuadratureError,
    QuadratureResult,
    QuadratureStatus,
    _DETotal,
    _de_value,
    _validate_de,
)
from ._real_samples import SIMDRealFunction as SIMDIntegrand
from ._quadrature_samples import (
    _scalar_samples,
    _vector_samples,
    _WeightedBlocks,
)


def _boundary(
    grid: Int, shift: Float64, alpha: Float64, target: Float64
) -> Int:
    # eta is strictly increasing. At every supported h these two
    # transformed coordinates enclose both truncation points.
    var lo = -13 * grid
    var hi = 6 * grid
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        var t = (Float64(mid) - shift) / Float64(grid)
        var eta = 2 * t - alpha * expm1(-t) + expm1(t) / 4
        if eta < target:
            lo = mid + 1
        else:
            hi = mid
    return lo


def _row[
    cosine: Bool, width: Int
](mut nodes: List[Float64], mut weights: List[Float64], level: Int,):
    comptime V = SIMD[.float64, width]
    comptime p = Float64(pi)
    var grid = 1 << level
    var h = 1 / Float64(grid)
    var alpha = 1 / sqrt(16 + 4 * log1p(p / h) / h)
    var shift = Float64(0.5) if cosine else Float64(0)
    var start = _boundary(
        grid, shift, alpha, Float64(-672) if cosine else Float64(-336)
    )
    var end = _boundary(grid, shift, alpha, 56)
    var first = Float64(2.25) + alpha
    for i in range(start, end, width):
        var n = iota[.float64, width](Float64(i))
        var u = n - shift
        var t = u * h
        var a = expm1(-t)
        var b = expm1(t) * 0.25
        var eta = 2 * t - a * alpha + b
        var slope = first + (a * alpha + b)
        # Work only with exp(-abs(eta)). In particular, near the
        # origin this never forms a large exponential or its square.
        var e = exp(-abs(eta))
        var d = t.eq(0).select(V(1), -expm1(-abs(eta)))
        var q = abs(u) * e / d
        var r = abs(t) * slope
        var derivative = t.lt(0).select(e * (r - d), (-r).fma(e, d)) / (d * d)
        comptime if not cosine:
            # Remove the singularity in t / (1 - exp(-eta)).
            q = t.eq(0).select(V(1 / (h * first)), q)
            derivative = t.eq(0).select(
                V(0.5 * (1 - (0.25 - alpha) / (first * first))), derivative
            )
        var position = t.gt(0).select(u + q, q) * p
        # u is integral or half-integral. On the right both phases
        # reduce to (-1)^n sin(pi*q), even if adding q to u loses it.
        var nearest = round(q)
        var phase = q - nearest
        comptime if cosine:
            phase = t.lt(0).select(0.5 - abs(phase), phase)
        var half = (nearest + t.gt(0).select(n, V(0))) * 0.5
        var base = sin(phase * p) * p
        var w = half.ne(round(half)).select(-base, base) * derivative
        for lane in range(min(width, end - i)):
            nodes.append(position[lane])
            weights.append(w[lane])


def _scaled(
    value: Float64, weight: Float64, fraction: Float64, exponent: Int
) -> Float64:
    if value == 0 or weight == 0:
        return 0
    var a = frexp(abs(value))
    var b = frexp(abs(weight))
    return _de_value(a[0] * b[0] / fraction, Int(a[1]) + Int(b[1]) - exponent)


struct OouraFourier[cosine: Bool](Copyable, Movable, Sized):
    """Owned grids for positive-axis sine or cosine integrals.

    Nodes and weights are independent of frequency. Integrations borrow
    an immutable plan, including when a budget ends within a level.
    """

    var _nodes: List[Float64]
    var _weights: List[Float64]
    var _end: List[Int]

    def __init__(out self, levels: Int = 8) raises QuadratureError:
        """Build 1 through 13 grids, or raise invalid_budget.

        O(2**levels) work and retained nodes, bounded by 19(2**levels−1).
        """
        if levels < 1 or levels > 13:
            raise QuadratureError.invalid_budget
        var capacity = 19 * ((1 << levels) - 1)
        self._nodes = List[Float64](capacity=capacity)
        self._weights = List[Float64](capacity=capacity)
        self._end = List[Int](capacity=levels)
        for level in range(levels):
            _row[Self.cosine, simd_width_of[Float64]()](
                self._nodes, self._weights, level
            )
            self._end.append(len(self._nodes))

    def __len__(self) -> Int:
        """Return the number of prepared levels in O(1)."""
        return len(self._end)

    def node_count(self) -> Int:
        """Return total prepared nodes across all levels in O(1)."""
        return len(self._nodes)

    def _apply[
        width: Int
    ](
        self,
        fill: Some[def(mut Array[Float64, width], Int) raises QuadratureError],
        omega: Float64,
        absolute: Float64,
        relative: Float64,
        budget: Int,
    ) raises QuadratureError -> QuadratureResult:
        if not isfinite(omega):
            raise QuadratureError.nonfinite_input
        _validate_de(absolute, relative, budget)
        if omega == 0:
            comptime if Self.cosine:
                raise QuadratureError.invalid_frequency
            else:
                return QuadratureResult(0, 0, 0, 0, QuadratureStatus.converged)
        var r = QuadratureResult(
            0, inf[.float64](), 0, 0, QuadratureStatus.exhausted
        )
        var inverse = 1 / abs(omega)
        var parts = frexp(abs(omega))
        var fraction = parts[0]
        var exponent = Int(parts[1])
        var values = Array[Float64, width](fill=0)
        var prior_small = False
        var any_signal = False
        var xs = self._nodes.unsafe_ptr()
        var weights = self._weights.unsafe_ptr()
        for level in range(len(self)):
            var start = r.evaluations
            var end = self._end[level]
            var total = _DETotal()
            var blocks = _WeightedBlocks[width]()
            var edge = Float64(0)
            while r.evaluations < end:
                var i = r.evaluations
                var count = min(width, min(end, budget) - i)
                if count == 0:
                    return r
                if count == width:
                    # SAFETY: [i,i+width) fits entirely within this
                    # level of the immutable, contiguous node table.
                    var x = (
                        xs.unsafe_load[width=width, alignment=8](i) * inverse
                    )
                    if not (isfinite(x) & x.gt(0)).reduce_and():
                        raise QuadratureError.arithmetic_failure
                    # SAFETY: all width elements of values are live.
                    values.unsafe_ptr().unsafe_store[width=width, alignment=8](
                        0, x
                    )
                else:
                    for lane in range(count):
                        var x = self._nodes[i + lane] * inverse
                        if not isfinite(x) or x <= 0:
                            raise QuadratureError.arithmetic_failure
                        values[lane] = x
                fill(values, count)
                if count == width:
                    # SAFETY: this whole group fits in the paired weight
                    # table and fill has initialized all width samples.
                    var w = weights.unsafe_load[width=width, alignment=8](i)
                    var y = values.unsafe_ptr().unsafe_load[
                        width=width, alignment=8
                    ](0)
                    blocks.add(total, y, w)
                else:
                    for j in range(count):
                        total.add(values[j], self._weights[i + j])
                if i == start:
                    edge += _scaled(
                        values[0], self._weights[i], fraction, exponent
                    )
                if i + count == end:
                    edge += _scaled(
                        values[count - 1],
                        self._weights[end - 1],
                        fraction,
                        exponent,
                    )
                r.evaluations += count
            blocks.flush(total)
            var shift = total.exponent - exponent
            var estimate = _de_value(total.signed.value() / fraction, shift)
            if not isfinite(estimate):
                raise QuadratureError.arithmetic_failure
            comptime if not Self.cosine:
                if omega < 0:
                    estimate = -estimate
            var change = abs(estimate - r.value)
            r.value = estimate
            r.levels += 1
            any_signal = any_signal or total.magnitude != 0
            if level == 0:
                continue
            var target = max(absolute, relative * abs(estimate))
            var rounding = _de_value(total.magnitude / fraction, shift - 49)
            r.error_estimate = max(change, max(edge, rounding))
            var small = change <= target
            if (
                level >= 3
                and prior_small
                and small
                and r.error_estimate <= target
            ):
                if not any_signal:
                    r.status = QuadratureStatus.sampled_zero
                    r.error_estimate = inf[.float64]()
                elif total.magnitude == 0:
                    r.status = QuadratureStatus.resolution_limit
                    r.error_estimate = inf[.float64]()
                else:
                    r.status = QuadratureStatus.converged
                break
            if level >= 3 and level + 1 == len(self):
                if rounding > target:
                    r.status = QuadratureStatus.resolution_limit
                elif edge > target:
                    r.status = QuadratureStatus.unresolved_tail
            prior_small = small
        return r

    def integrate(
        self,
        f: Some[def(Float64) -> Float64],
        omega: Float64,
        *,
        absolute_tolerance: Float64 = 1e-12,
        relative_tolerance: Float64 = 1e-12,
        max_evaluations: Int = 24577,
    ) raises QuadratureError -> QuadratureResult:
        """Integrate f(x) times sin(omega*x) or cos(omega*x) for x > 0.

        Require a convergent integral with f decaying at infinity.
        Finite frequency, tolerances as for sinh_sinh and a nonnegative
        budget. At zero frequency return zero for sine without calls and
        raise invalid_frequency for cosine. Reject unrepresentable
        abscissae, samples and results. Borrow f and visit each grid
        independently in increasing order without undoing effects.
        Return the last complete estimate or zero if none. Check status,
        as convergence and truncation tests are only heuristics.
        O(evaluations + 1) work and O(1) scratch per call.
        """

        def fill(
            mut x: Array[Float64, 1], count: Int
        ) raises QuadratureError {f}:
            _scalar_samples(f, x, count)

        return self._apply[1](
            fill, omega, absolute_tolerance, relative_tolerance, max_evaluations
        )

    def integrate[
        width: Int = 1
    ](
        self,
        f: Some[SIMDIntegrand],
        omega: Float64,
        *,
        absolute_tolerance: Float64 = 1e-12,
        relative_tolerance: Float64 = 1e-12,
        max_evaluations: Int = 24577,
    ) raises QuadratureError -> QuadratureResult:
        """As scalar integrate with groups of 1, 2, 4 or 8, then scalar tails.

        Use O(width) scratch and stop at a nonfinite group.
        """

        def fill(
            mut x: Array[Float64, width], count: Int
        ) raises QuadratureError {f}:
            _vector_samples[width, width](f, x, count)

        return self._apply[width](
            fill, omega, absolute_tolerance, relative_tolerance, max_evaluations
        )


comptime OouraSine = OouraFourier[False]
comptime OouraCosine = OouraFourier[True]
