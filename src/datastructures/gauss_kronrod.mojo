"""Adaptive finite-interval integration with an embedded Gauss rule."""

from std.builtin.globals import global_constant
from std.collections import Array, BinaryHeap
from std.math import isfinite, inf
from ._compensated import _Compensated, _compensated_add
from ._real_samples import SIMDRealFunction as SIMDIntegrand
from ._quadrature_samples import _scalar_samples, _vector_samples
from .quadrature import (
    _gauss_table,
    _legendre,
    _from_edge,
    _mean_area,
    _validate_de,
    QuadratureError,
    QuadratureStatus,
)


def _extension[n: Int]() -> Array[Float64, n + 2]:
    """Legendre coefficients of the Stieltjes extension of P_n."""
    var coef = Array[Float64, n + 2](fill=0)
    coef[n + 1] = 1
    # Expand P_n P_k in the Legendre basis. Its lowest degree is n-k.
    # At odd k orthogonality to the extension determines one new term.
    var prev = Array[Float64, 2 * n + 1](fill=0)
    var product = Array[Float64, 2 * n + 1](fill=0)
    product[n] = 1
    for k in range(1, n + 1):
        var next = Array[Float64, 2 * n + 1](fill=0)
        for j in range(n - k + 1, n + k, 2):
            var a = product[j] * Float64(2 * k - 1) / Float64(k * (2 * j + 1))
            next[j + 1] += a * Float64(j + 1)
            next[j - 1] += a * Float64(j)
        for j in range(n - k + 2, n + k, 2):
            next[j] -= prev[j] * Float64(k - 1) / Float64(k)
        if k % 2:
            var r = n - k
            var sum = Float64(0)
            for j in range(r + 2, n + 2, 2):
                sum += coef[j] * next[j] / Float64(2 * j + 1)
            coef[r] = -sum * Float64(2 * r + 1) / next[r]
        prev = product^
        product = next^
    return coef^


def _evaluate[
    size: Int
](c: Array[Float64, size], x: Float64) -> Tuple[Float64, Float64]:
    # Bonnet's recurrence for the extension and its derivative.
    var p = Float64(1)
    var q = x
    var u = Float64(0)
    var v = Float64(1)
    var value = c[0] + c[1] * x
    var derivative = c[1]
    for j in range(2, size):
        var a = Float64(2 * j - 1)
        var b = Float64(j - 1)
        var pn = (a * x * q - b * p) / Float64(j)
        var dn = (a * (q + x * v) - b * u) / Float64(j)
        value += c[j] * pn
        derivative += c[j] * dn
        p = q
        q = pn
        u = v
        v = dn
    return value, derivative


def _extra_root[
    size: Int
](c: Array[Float64, size], var lo: Float64, var hi: Float64) -> Float64:
    # Each gap of the Gauss rule contains exactly one additional root.
    var sign = _evaluate(c, lo)[0] < 0
    var x = (lo + hi) / 2
    for _ in range(20):
        var (y, dy) = _evaluate(c, x)
        if y == 0:
            break
        if (y < 0) == sign:
            lo = x
        else:
            hi = x
        var next = x - y / dy if dy != 0 else (lo + hi) / 2
        if next == x:
            break
        x = next if lo < next and next < hi else (lo + hi) / 2
    return x


def _rule[order: Int]() -> Array[Float64, 3 * order]:
    """Build ascending nodes and the two corresponding weight vectors once."""
    comptime assert order in (15, 21, 31), "Kronrod order must be 15, 21 or 31"
    comptime n = (order - 1) // 2
    var gauss = _gauss_table[n]()
    var extension = _extension[n]()
    var out = Array[Float64, 3 * order](fill=0)
    for i in range(n + 1):
        var j = i // 2
        var x = Float64(0)
        var g = Float64(0)
        var derivative: Float64
        if i % 2:
            x = gauss[j]
            g = gauss[n + j]
            derivative = _legendre(n, x)[1] * _evaluate(extension, x)[0]
        else:
            if i != n:
                var left = gauss[j - 1] if j else Float64(-1)
                x = _extra_root(extension, left, gauss[j])
            derivative = _legendre(n, x)[0] * _evaluate(extension, x)[1]
        var k = g + 2 / (Float64(n + 1) * derivative)
        var right = order - 1 - i
        out[i] = x
        out[right] = -x
        out[order + i] = k
        out[order + right] = k
        out[2 * order + i] = g
        out[2 * order + right] = g
    return out^


@fieldwise_init
struct KronrodResult(ImplicitlyCopyable):
    """Owned result on the last complete partition, zero before the first.

    error_estimate is an absolute indicator, infinite before a valid
    panel or when all active samples are zero on a nonempty interval.
    evaluations counts points, including a partial split. panels counts
    live leaves. Convergence cannot certify arbitrary functions.
    """

    var value: Float64
    var error_estimate: Float64
    var evaluations: Int
    var panels: Int
    var status: QuadratureStatus


@fieldwise_init
struct _Panel(Comparable, ImplicitlyCopyable):
    var lo: Float64
    var hi: Float64
    var value: Float64
    var error: Float64
    var floor: Float64
    var signal: Bool

    def __lt__(self, other: Self) -> Bool:
        if self.error == other.error:
            return self.lo > other.lo
        return self.error < other.error

    def __eq__(self, other: Self) -> Bool:
        return self.error == other.error and self.lo == other.lo


def _panel[
    order: Int
](
    fill: Some[def(mut Array[Float64, order]) raises QuadratureError],
    lo: Float64,
    hi: Float64,
) raises QuadratureError -> Optional[_Panel]:
    comptime table = _rule[order]()
    ref data = global_constant[table]()
    var a = Array[Float64, order](fill=0)
    var last = lo
    for i in range(order):
        var z = data[i]
        var t = (1 - abs(z)) / 2
        var x = _from_edge(lo, hi, t) if z <= 0 else _from_edge(hi, lo, t)
        if not (last < x and x < hi):
            return None
        a[i] = x
        last = x
    fill(a)
    var peak = Float64(0)
    for i in range(order):
        peak = max(peak, abs(a[i]))
    if peak == 0:
        return _Panel(lo, hi, 0, 0, 0, False)
    # Accumulate both embedded estimates in parallel with a fixed
    # reduction order independent of the function's evaluation width.
    comptime Pair = SIMD[.float64, 2]
    var sum = Pair(0)
    var carry = Pair(0)
    var weights = Pair(0)
    var wc = Pair(0)
    var magnitude = Float64(0)
    for i in range(order):
        var w = Pair(data[order + i], data[2 * order + i])
        var term = w * (a[i] / peak)
        sum, carry = _compensated_add[2](sum, carry, term)
        weights, wc = _compensated_add[2](weights, wc, w)
        magnitude += abs(term[0])
    var mass = weights + wc
    var means = (sum + carry) / mass
    var k = _mean_area(
        lo, hi, max(Float64(-1), min(Float64(1), means[0])), peak
    )
    var g = _mean_area(
        lo, hi, max(Float64(-1), min(Float64(1), means[1])), peak
    )
    var floor = _mean_area(
        lo, hi, 1.7763568394002505e-15 * (magnitude / mass[0]), peak
    )
    var error = max(abs(k - g), floor)
    if not isfinite(error):
        raise QuadratureError.arithmetic_failure
    return _Panel(lo, hi, k, error, floor, True)


def _adaptive[
    order: Int
](
    fill: Some[def(mut Array[Float64, order]) raises QuadratureError],
    a: Float64,
    b: Float64,
    absolute: Float64,
    relative: Float64,
    budget: Int,
) raises QuadratureError -> KronrodResult:
    if not isfinite(a) or not isfinite(b):
        raise QuadratureError.nonfinite_input
    _validate_de(absolute, relative, budget)
    var result = KronrodResult(
        0, inf[.float64](), 0, 0, QuadratureStatus.exhausted
    )
    if a == b:
        result.status = QuadratureStatus.converged
        result.error_estimate = 0
        return result
    if budget < order:
        return result
    var initial = _panel[order](fill, min(a, b), max(a, b))
    if not initial:
        result.status = QuadratureStatus.resolution_limit
        return result
    var current = initial.value()
    result.evaluations = order
    var values = _Compensated()
    var errors = _Compensated()
    var floors = _Compensated()
    values.add(current.value)
    errors.add(current.error)
    floors.add(current.floor)
    var signals = Int(current.signal)
    # Keep one live panel outside the heap to avoid allocating for
    # the common case of an interval accepted on the first attempt.
    var pending = BinaryHeap[_Panel]()
    while True:
        result.panels = len(pending) + 1
        result.value = -values.value() if b < a else values.value()
        result.error_estimate = max(Float64(0), errors.value())
        if not isfinite(result.value) or not isfinite(errors.value()):
            raise QuadratureError.arithmetic_failure
        if not signals:
            result.status = QuadratureStatus.sampled_zero
            result.error_estimate = inf[.float64]()
            return result
        var target = max(absolute, relative * abs(result.value))
        if result.error_estimate <= target:
            result.status = QuadratureStatus.converged
            return result
        if result.error_estimate <= floors.value():
            result.status = QuadratureStatus.resolution_limit
            return result
        if budget - result.evaluations < 2 * order:
            return result
        if len(pending) and current < pending.peek():
            pending.push(current)
            current = pending.pop()
        var mid = _from_edge(current.lo, current.hi, 0.5)
        var left = _panel[order](fill, current.lo, mid)
        if not left:
            result.status = QuadratureStatus.resolution_limit
            return result
        result.evaluations += order
        var right = _panel[order](fill, mid, current.hi)
        if not right:
            result.status = QuadratureStatus.resolution_limit
            return result
        result.evaluations += order
        # Both subintervals are complete. Replace the parent atomically.
        values.add(-current.value)
        errors.add(-current.error)
        floors.add(-current.floor)
        signals -= Int(current.signal)
        var l = left.value()
        var r = right.value()
        values.add(l.value)
        values.add(r.value)
        errors.add(l.error)
        errors.add(r.error)
        floors.add(l.floor)
        floors.add(r.floor)
        signals += Int(l.signal) + Int(r.signal)
        current = l
        pending.push(r)


def gauss_kronrod[
    order: Int = 15
](
    f: Some[def(Float64) -> Float64],
    a: Float64,
    b: Float64,
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> KronrodResult:
    """Integrate on a finite interval with an embedded 15, 21 or 31 point rule.

    Check finite bounds, nonnegative budget and tanh_sinh tolerances
    before sampling. Equal limits return zero. Reverse limits negate
    the result. Visit open nodes in ascending order within each panel.
    Split the largest estimated error first while a complete split fits.
    Stop on nonfinite evaluation or unrepresentable result. No references
    escape and callback effects persist. With k panels and order n, use
    O(1+nk+k log(k+1)) work plus calls and O(n+k) space.
    """

    def fill(mut x: Array[Float64, order]) raises QuadratureError {f}:
        _scalar_samples(f, x, order)

    return _adaptive[order](
        fill, a, b, absolute_tolerance, relative_tolerance, max_evaluations
    )


def gauss_kronrod[
    order: Int = 15, width: Int = 1
](
    f: Some[SIMDIntegrand],
    a: Float64,
    b: Float64,
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> KronrodResult:
    """As the scalar rule, evaluating independent groups of 1, 2, 4 or 8.

    Use scalar tails. Count actual points. Reject a nonfinite group.
    """

    def fill(mut x: Array[Float64, order]) raises QuadratureError {f}:
        _vector_samples[width, order](f, x, order)

    return _adaptive[order](
        fill, a, b, absolute_tolerance, relative_tolerance, max_evaluations
    )
