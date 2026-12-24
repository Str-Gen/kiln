"""Adaptive centered and one-sided finite differences on uniform local grids."""
from std.collections import Array, ImmSpan
from std.math import isfinite, pow


enum DifferenceStatus(Equatable, ImplicitlyCopyable, Writable):
    """Stop when the estimate meets tolerance, the budget ends or nodes collide.
    """

    case tolerance_met
    case budget_exhausted
    case step_limit


enum DifferenceError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid options, no valid initial grid or a nonfinite evaluation."""

    case nonfinite_input
    case invalid_budget
    case invalid_tolerance
    case invalid_step
    case nonfinite_sample
    case nonfinite_result


@fieldwise_init
struct AdaptiveDifference(ImplicitlyCopyable):
    """Best slope, estimated absolute error, its step, total samples and stop reason.
    """

    var value: Float64
    var error: Float64
    var step: Float64
    var evaluations: Int
    var status: DifferenceStatus


trait DifferenceFunction:
    """Evaluate independent points without side effects.

    Implement width one for scalar tails. All lanes must follow the
    same scalar function. A group can repeat a live point to fill an
    inactive lane. No value from another lane may affect the result.
    """

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        ...


def _weight(n: Int, i: Int, central: Bool) -> Float64:
    # Lagrange basis derivative at zero, omitting the common 1/h.
    if i > n:
        return 0
    var a = 1
    var b = i
    for j in range(1, i + 1):
        a *= n - j + 1
        b *= n + j if central else j
    return Float64(a if i % 2 else -a) / Float64(b)


def _step_scale(order: Int) -> Float64:
    comptime eps = Float64(2.220446049250313e-16)
    var factor = Float64(3)
    if order == 4:
        factor = 11.25
    elif order == 6:
        factor = 1.0 / 168
    elif order == 8:
        factor = 551.25
    return pow(factor * eps, 1 / Float64(order + 1))


@inline(.always)
def _grid[
    order: Int, side: Int, width: Int
](
    x: SIMD[.float64, width],
    h: SIMD[.float64, width],
    mut a: Array[SIMD[.float64, width], order + 2],
) -> SIMD[.bool, width]:
    var valid = h.gt(0) & isfinite(h)
    comptime if side == 0:
        var lo = x
        var hi = x
        comptime for j in range(order // 2 + 1):
            var d = Float64(j + 1) * h
            var up = x + d
            var down = x - d
            valid &= isfinite(up) & isfinite(down) & up.gt(hi) & down.lt(lo)
            a[j * 2] = up
            a[j * 2 + 1] = down
            hi = up
            lo = down
    else:
        a[0] = x
        comptime for j in range(1, order + 2):
            var y = x + Float64(side * j) * h
            valid &= isfinite(y)
            comptime if side == 1:
                valid &= y.gt(a[j - 1])
            else:
                valid &= y.lt(a[j - 1])
            a[j] = y
    return valid


@inline(.always)
def _estimate[
    order: Int, side: Int, width: Int
](
    a: Array[SIMD[.float64, width], order + 2], h: SIMD[.float64, width]
) raises DifferenceError -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
    comptime V = SIMD[.float64, width]
    comptime central = side == 0
    comptime p = order // 2 if central else order
    comptime eps = Float64(2.220446049250313e-16)
    var slope = V(0)
    var correction = V(0)
    var roundoff = V(0)
    comptime for j in range(1, p + 2):
        comptime w = _weight(p, j, central)
        comptime v = _weight(p + 1, j, central)
        comptime lhs = 2 * j - 2 if central else j
        comptime rhs = 2 * j - 1 if central else 0
        var delta = a[lhs] - a[rhs]
        comptime if j <= p:
            slope += w * delta
            roundoff += eps * abs(w) * abs(a[lhs]) + eps * abs(w) * abs(a[rhs])
        correction += (v - w) * delta
    var value = (-slope if side < 0 else slope) / h
    var error = (abs(correction) + roundoff) / h
    if not (isfinite(value) & isfinite(error)).reduce_and():
        raise DifferenceError.nonfinite_result
    return value, error


def _options[
    order: Int, side: Int
](
    step: Float64, abs_tol: Float64, rel_tol: Float64, max_evaluations: Int
) raises DifferenceError:
    comptime assert order in (
        2,
        4,
        6,
        8,
    ), "difference order must be 2, 4, 6 or 8"
    comptime assert side in (-1, 0, 1), "difference side must be -1, 0 or 1"
    if (
        not isfinite(abs_tol)
        or not isfinite(rel_tol)
        or abs_tol < 0
        or rel_tol < 0
    ):
        raise DifferenceError.invalid_tolerance
    if max_evaluations < order + 2:
        raise DifferenceError.invalid_budget
    if not isfinite(step) or step < 0:
        raise DifferenceError.invalid_step


def _refine[
    order: Int, side: Int, width: Int
](
    fill: Some[
        def(mut Array[SIMD[.float64, width], order + 2]) raises DifferenceError
    ],
    x: SIMD[.float64, width],
    step: Float64,
    abs_tol: Float64,
    rel_tol: Float64,
    max_evaluations: Int,
) raises DifferenceError -> Array[AdaptiveDifference, width]:
    comptime V = SIMD[.float64, width]
    if not isfinite(x).reduce_and():
        raise DifferenceError.nonfinite_input
    var h = V(step)
    if step == 0:
        comptime scale = _step_scale(order)
        h = scale * abs(x).gt(1).select(abs(x), V(1))
    var previous = V(0)
    var best = Array[AdaptiveDifference, width](
        fill=AdaptiveDifference(0, 0, 0, 0, DifferenceStatus.budget_exhausted)
    )
    var a = Array[V, order + 2](fill=V(0))
    var active = SIMD[.bool, width](fill=True)
    var used = 0
    while used <= max_evaluations - (order + 2):
        # Round each displacement on the sampled side. Halving an odd
        # number of ulps may otherwise give uneven inner and outer nodes.
        h = x - (x - h) if side < 0 else (x + h) - x
        var valid = _grid[order, side, width](x, h, a)
        if used:
            valid &= h.lt(previous)
        if not valid.reduce_and():
            if not used:
                raise DifferenceError.invalid_step
            comptime for j in range(width):
                if active[j] and not valid[j]:
                    best[j].status = DifferenceStatus.step_limit
            active &= valid
            if not active.reduce_or():
                break
        comptime if width > 1:
            if not active.reduce_and():
                # Repeat a complete live grid. Even a function defined
                # only on a half-interval sees no out-of-domain filler.
                var source = 0
                while not active[source]:
                    source += 1
                comptime for k in range(order + 2):
                    a[k] = active.select(a[k], V(a[k][source]))
                h = active.select(h, V(h[source]))
        fill(a)
        used += order + 2
        var value, error = _estimate[order, side, width](a, h)
        var met = error.le(abs_tol + rel_tol * abs(value))
        comptime for j in range(width):
            if active[j]:
                if used == order + 2 or error[j] < best[j].error or met[j]:
                    best[j].value = value[j]
                    best[j].error = error[j]
                    best[j].step = h[j]
                best[j].evaluations = used
                if met[j]:
                    best[j].status = DifferenceStatus.tolerance_met
        active &= ~met
        if not active.reduce_or():
            break
        previous = h
        h *= 0.5
    return best^


def adaptive_difference[
    order: Int = 6, side: Int = 0
](
    f: Some[def(Float64) -> Float64],
    x: Float64,
    *,
    step: Float64 = 0,
    abs_tol: Float64 = 1e-10,
    rel_tol: Float64 = 1e-10,
    max_evaluations: Int = 128,
) raises DifferenceError -> AdaptiveDifference:
    """Estimate a first derivative at x with orders 2, 4, 6 or 8.

    Select a centered (0), forward (1) or backward (-1) grid. Require
    finite x, nonnegative finite tolerances and step, and at least
    order+2 evaluations. Zero step chooses a scale. Validate each grid
    before sampling. Reject nonfinite samples and results. Each full
    level takes order+2 calls. Halve the step until tolerance is met,
    a full level no longer fits the budget or the grid loses resolution.
    In the last two cases return the least estimated error so far.
    Estimates are local indicators. Borrow f and retain no references.
    No rollback of callback effects. For k samples use O(k) work plus
    calls and O(order) scratch.
    """

    def fill(mut a: Array[Float64, order + 2]) raises DifferenceError {f}:
        for i in range(order + 2):
            var y = f(a[i])
            if not isfinite(y):
                raise DifferenceError.nonfinite_sample
            a[i] = y

    _options[order, side](step, abs_tol, rel_tol, max_evaluations)
    var result = _refine[order, side, 1](
        fill, x, step, abs_tol, rel_tol, max_evaluations
    )
    return result[0]


def adaptive_difference[
    order: Int = 6, side: Int = 0, width: Int = 1
](
    f: Some[DifferenceFunction],
    x: Float64,
    *,
    step: Float64 = 0,
    abs_tol: Float64 = 1e-10,
    rel_tol: Float64 = 1e-10,
    max_evaluations: Int = 128,
) raises DifferenceError -> AdaptiveDifference:
    """Apply the same contract with independent SIMD samples.

    Count points, including a scalar tail. Use width 1, 2, 4 or 8.
    An invalid sample fails the whole group. Borrow f without mutation.
    Use O(order) scratch and linear work in the number of samples.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
    ), "difference width must be 1, 2, 4 or 8"

    def fill(mut a: Array[Float64, order + 2]) raises DifferenceError {f}:
        var i = 0
        comptime if width > 1 and width <= order + 2:
            var ptr = a.unsafe_ptr()
            while i <= order + 2 - width:
                # SAFETY: this full group fits the fixed array. Read
                # all its points before replacing them by the results.
                var y = f.evaluate[width](
                    ptr.unsafe_load[width=width, alignment=8](i)
                )
                if not isfinite(y).reduce_and():
                    raise DifferenceError.nonfinite_sample
                ptr.unsafe_store[width=width, alignment=8](i, y)
                i += width
        while i < order + 2:
            var y = f.evaluate[1](a[i])
            if not isfinite(y):
                raise DifferenceError.nonfinite_sample
            a[i] = y
            i += 1

    _options[order, side](step, abs_tol, rel_tol, max_evaluations)
    var result = _refine[order, side, 1](
        fill, x, step, abs_tol, rel_tol, max_evaluations
    )
    return result[0]


def adaptive_differences[
    order: Int = 6, side: Int = 0, width: Int = 1
](
    f: Some[DifferenceFunction],
    points: ImmSpan[Float64, _],
    *,
    step: Float64 = 0,
    abs_tol: Float64 = 1e-10,
    rel_tol: Float64 = 1e-10,
    max_evaluations: Int = 128,
) raises DifferenceError -> List[AdaptiveDifference]:
    """Apply adaptive_difference independently to each center.

    Use the same options and a per-point evaluation budget. Group
    complete sets of 1, 2, 4 or 8 centers, then run a scalar tail.
    Repeat live samples in inactive lanes without charging completed
    points. Borrow f and points, returning fresh results in input
    order. Validate options even for an empty result. Any error
    discards partial results. For n centers and k logical evaluations,
    use O(n) output, O(order*width) scratch and O(n+k+1) work at
    fixed width plus callbacks.
    """
    comptime assert width in (
        1,
        2,
        4,
        8,
    ), "difference width must be 1, 2, 4 or 8"
    _options[order, side](step, abs_tol, rel_tol, max_evaluations)
    var out = List[AdaptiveDifference](capacity=len(points))
    var i = 0
    comptime if width > 1:
        comptime V = SIMD[.float64, width]

        def fill(mut a: Array[V, order + 2]) raises DifferenceError {f}:
            for j in range(order + 2):
                var y = f.evaluate[width](a[j])
                if not isfinite(y).reduce_and():
                    raise DifferenceError.nonfinite_sample
                a[j] = y

        var src = points.unsafe_ptr()
        while i <= len(points) - width:
            # SAFETY: all width Float64 centers belong to the live span.
            var x = src.unsafe_load[width=width, alignment=8](i)
            var group = _refine[order, side, width](
                fill, x, step, abs_tol, rel_tol, max_evaluations
            )
            for j in range(width):
                out.append(group[j])
            i += width
    while i < len(points):
        out.append(
            adaptive_difference[order, side, 1](
                f,
                points[i],
                step=step,
                abs_tol=abs_tol,
                rel_tol=rel_tol,
                max_evaluations=max_evaluations,
            )
        )
        i += 1
    return out^
