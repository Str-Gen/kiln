"""Native integration rules. See docs/quadrature.md."""

from std.bit import count_leading_zeros
from std.collections import Array, ImmSpan
from std.math import log, cos, cosh, sinh, exp, frexp, ldexp, inf, isfinite
from std.builtin.globals import global_constant
from ._compensated import _Compensated
from std.memory import bitcast


enum QuadratureError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples or integration arithmetic."""

    case length_mismatch
    case nonfinite_input
    case arithmetic_failure
    case nonfinite_evaluation
    case invalid_budget
    case invalid_scale
    case invalid_tolerance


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


enum QuadratureStatus(Equatable, ImplicitlyCopyable, Writable):
    """Outcome of a bounded refinement, with heuristic error diagnostics."""

    case converged
    case exhausted
    case resolution_limit
    case unresolved_tail
    case sampled_zero


@fieldwise_init
struct QuadratureResult(ImplicitlyCopyable):
    """Owned estimate from the last complete level, or zero before one.

    error_estimate is infinite without two levels, except on empty
    intervals. evaluations counts every callback, including those from an
    unfinished level. levels counts only complete grids. Convergence is a
    numerical stopping test and cannot certify arbitrary functions.
    On nonempty intervals sampled_zero means every evaluation was zero.
    Its estimate is zero with infinite error. Split at known features or
    vary the scale before interpreting the result.
    """

    var value: Float64
    var error_estimate: Float64
    var evaluations: Int
    var levels: Int
    var status: QuadratureStatus


def _de_scale(x: Float64, e: Int) -> Float64:
    # Negative shift in a reduction. Drop terms beyond the relative range
    # of normal numbers. Severe cancellation is tested against the L1 sum.
    return ldexp(x, Int32(e)) if e >= -1022 else Float64(0)


def _de_value(x: Float64, e: Int) -> Float64:
    # Restore a base-two scale without materializing a power outside
    # the normal range. Round into subnormals only on the last multiply.
    if x == 0:
        return x
    var pair = frexp(x)
    var power = Int(pair[1]) + e
    if power > 1024:
        return inf[.float64]()
    if power == 1024:
        return ldexp(pair[0] * 2, Int32(1023))
    if power < -1074:
        return 0
    if power < -1022:
        return ldexp(ldexp(pair[0], Int32(power + 1022)), Int32(-1022))
    return ldexp(pair[0], Int32(power))


struct _DETotal:
    # Keep one exponent for the signed and absolute sums of all grid
    # samples. The factor h = 2**-level is applied only at extraction.
    var exponent: Int
    var signed: _Compensated
    var magnitude: Float64

    def __init__(out self):
        self.exponent = -4096
        self.signed = _Compensated()
        self.magnitude = 0

    def add(mut self, y: Float64, weight: Float64):
        if y == 0:
            return
        var a = frexp(y)
        var b = frexp(weight)
        var e = Int(a[1]) + Int(b[1])
        if e > self.exponent:
            var delta = self.exponent - e
            var previous = _de_scale(self.signed.value(), delta)
            self.signed = _Compensated()
            self.signed.add(previous)
            self.magnitude = _de_scale(self.magnitude, delta)
            self.exponent = e
        var term = _de_scale(a[0] * b[0], e - self.exponent)
        self.signed.add(term)
        self.magnitude += abs(term)


def _finite_factor(t: Float64) -> Tuple[Float64, Float64]:
    var pi = Float64(3.141592653589793)
    var q = exp(-pi * sinh(t))
    var delta = q / (1 + q)
    return delta, pi * cosh(t) * delta / (1 + q)


def _finite_coefficients() -> Array[Float64, 386]:
    var data = Array[Float64, 386](fill=0)
    for i in range(193):
        var (delta, weight) = _finite_factor(Float64(i) / 32)
        data[2 * i] = delta
        data[2 * i + 1] = weight
    return data^


def _finite_node[
    table: Bool
](k: Int, level: Int, t: Float64) -> Tuple[Float64, Float64]:
    comptime if table:
        if level <= 5:
            comptime data = _finite_coefficients()
            ref factors = global_constant[data]()
            var i = abs(k) << (6 - level)
            return factors[i], factors[i + 1]
    return _finite_factor(t)


def _validate_de(
    absolute: Float64, relative: Float64, budget: Int
) raises QuadratureError:
    if (
        not isfinite(absolute)
        or not isfinite(relative)
        or absolute < 0
        or relative > 1
        or relative < 0
        or (absolute == 0 and relative == 0)
    ):
        raise QuadratureError.invalid_tolerance
    if budget < 0:
        raise QuadratureError.invalid_budget


struct _DEState:
    var result: QuadratureResult
    var total: _DETotal
    var last: Array[Float64, 2]
    var tail: Array[Float64, 2]
    var fraction: Float64
    var exponent: Int
    var previous_small: Bool

    def __init__(out self, scale: Float64):
        self.result = QuadratureResult(
            0, inf[.float64](), 0, 0, QuadratureStatus.exhausted
        )
        self.total = _DETotal()
        self.last = Array[Float64, 2](fill=-1)
        self.tail = Array[Float64, 2](fill=0)
        var pair = frexp(scale)
        self.fraction = pair[0]
        self.exponent = Int(pair[1])
        self.previous_small = False

    def add(
        mut self,
        value: Float64,
        weight: Float64,
        distance: Float64,
        side: Int,
        t: Float64,
    ) raises QuadratureError:
        self.result.evaluations += 1
        if not isfinite(value):
            raise QuadratureError.nonfinite_evaluation
        if t > self.last[side]:
            self.last[side] = t
            self.tail[side] = 4 * (abs(value) * distance)
        self.total.add(value, weight * 0.5 if t == 6 else weight)

    def finish(
        mut self, absolute: Float64, relative: Float64
    ) raises QuadratureError -> Bool:
        # Only commit a new value when the full set of new nodes is in.
        if self.result.evaluations == 0:
            self.result.status = QuadratureStatus.resolution_limit
            return True
        var level = self.result.levels
        var shift = self.exponent + self.total.exponent - level
        var current = _de_value(
            self.total.signed.value() * self.fraction, shift
        )
        if not isfinite(current):
            raise QuadratureError.arithmetic_failure
        var change = abs(current - self.result.value)
        self.result.value = current
        self.result.levels += 1
        if level == 0:
            return False
        var target = max(absolute, relative * abs(current))
        var rounding = _de_value(
            self.total.magnitude * abs(self.fraction), shift - 49
        )
        var omitted = self.tail[0] + self.tail[1]
        self.result.error_estimate = max(change, max(omitted, rounding))
        var small = change <= target
        if (
            level >= 3
            and small
            and self.previous_small
            and self.result.error_estimate <= target
        ):
            # No signal can also mean that every node missed the support.
            # Cancellation has a positive absolute sum and follows the
            # regular tolerance and roundoff tests.
            if self.total.magnitude == 0:
                self.result.status = QuadratureStatus.sampled_zero
                self.result.error_estimate = inf[.float64]()
            else:
                self.result.status = QuadratureStatus.converged
            return True
        if level >= 8:
            if rounding > target:
                self.result.status = QuadratureStatus.resolution_limit
                return True
            if omitted > target:
                self.result.status = QuadratureStatus.unresolved_tail
                return True
        self.previous_small = small
        return False


def _finite_de[
    distances: Bool, table: Bool = True
](
    f: Some[def(Float64, Float64) -> Float64],
    a: Float64,
    b: Float64,
    absolute: Float64,
    relative: Float64,
    budget: Int,
) raises QuadratureError -> QuadratureResult:
    if not isfinite(a) or not isfinite(b):
        raise QuadratureError.nonfinite_input
    _validate_de(absolute, relative, budget)
    if a == b:
        return QuadratureResult(0, 0, 0, 0, QuadratureStatus.converged)
    var lo = min(a, b)
    var hi = max(a, b)
    var width = hi - lo
    if not isfinite(width):
        raise QuadratureError.arithmetic_failure
    var state = _DEState(b - a)
    for level in range(18):
        var limit = 6 << level
        var h = ldexp(Float64(1), Int32(-level))
        # Old abscissae are now the even nodes. Keep their sum and add
        # only odd nodes, using half-weights at the two original ends.
        for k in range(
            -limit + Int(level != 0), limit + 1, 1 if level == 0 else 2
        ):
            var t = Float64(abs(k)) * h
            var (delta, weight) = _finite_node[table](k, level, t)
            var distance = width * delta
            var x: Float64
            var y: Float64
            comptime if distances:
                if distance == 0:
                    continue
                x = width - distance if k > 0 else distance
                y = distance if k > 0 else width - distance
            else:
                x = _from_edge(hi, lo, delta) if k > 0 else _from_edge(
                    lo, hi, delta
                )
                if x <= lo or x >= hi:
                    continue
                y = 0
            if state.result.evaluations == budget:
                return state.result
            state.add(f(x, y), weight, distance, Int(k > 0), t)
        if state.finish(absolute, relative):
            break
    return state.result


def tanh_sinh(
    f: Some[def(Float64) -> Float64],
    a: Float64,
    b: Float64,
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> QuadratureResult:
    """Integrate over the open interior of finite a,b with finite width.

    Check finite nonnegative tolerances (at least one positive) and a
    relative tolerance at most one. Require a nonnegative callback budget.
    Equal bounds give zero without calls. Reverse bounds reverse the sign. Stop on nonfinite evaluation
    or estimate. The borrowed callback can have effects that persist.
    Require two successive changes within max(absolute,relative*abs(value))
    and check tail and rounding indicators. Return sampled_zero if all
    interior samples are zero at this stop. No rigorous error bound.
    Linear work in at most 1572865 grid points, O(1) scratch.
    """

    def unary(x: Float64, unused: Float64) {f} -> Float64:
        return f(x)

    return _finite_de[False](
        unary, a, b, absolute_tolerance, relative_tolerance, max_evaluations
    )


def tanh_sinh_distances(
    f: Some[def(Float64, Float64) -> Float64],
    a: Float64,
    b: Float64,
    *,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> QuadratureResult:
    """As tanh_sinh, passing positive distances from the lower and upper
    bounds in that order. Retain the nearer distance without subtraction.
    Prefer this form for integrable singularities at nonzero endpoints.
    Same validation, costs, budget and side effects as tanh_sinh.
    """
    return _finite_de[True](
        f, a, b, absolute_tolerance, relative_tolerance, max_evaluations
    )


def _semi_factor(t: Float64) -> Tuple[Float64, Float64]:
    var half_pi = Float64(1.5707963267948966)
    var x = exp(half_pi * sinh(t))
    return x, (half_pi * cosh(t)) * x


def _semi_coefficients() -> Array[Float64, 770]:
    var data = Array[Float64, 770](fill=0)
    for i in range(385):
        var (delta, weight) = _semi_factor(Float64(i - 192) / 32)
        data[2 * i] = delta
        data[2 * i + 1] = weight
    return data^


def _semi_node[
    table: Bool
](k: Int, level: Int, h: Float64) -> Tuple[Float64, Float64]:
    comptime if table:
        if level <= 5:
            comptime data = _semi_coefficients()
            ref factors = global_constant[data]()
            var i = (k + (6 << level)) << (6 - level)
            return factors[i], factors[i + 1]
    return _semi_factor(Float64(k) * h)


def _power_tail(edge: Float64, inner: Float64) -> Float64:
    # Both samples are 4 * distance * abs(f). Test for decay per unit
    # log(distance) on the last unit interval of transformed coordinates.
    if edge == 0:
        return 0
    if edge >= inner:
        return inf[.float64]()
    var drop = log(inner) - log(edge)
    if drop <= 0:
        return inf[.float64]()
    var spacing = Float64(1.5707963267948966) * (
        sinh(Float64(6)) - sinh(Float64(5))
    )
    return edge * max(Float64(1), 0.5 * spacing / drop)


def _semi_de[
    table: Bool
](
    f: Some[def(Float64) -> Float64],
    a: Float64,
    to_left: Bool,
    scale: Float64,
    absolute: Float64,
    relative: Float64,
    budget: Int,
) raises QuadratureError -> QuadratureResult:
    if not isfinite(a):
        raise QuadratureError.nonfinite_input
    if not isfinite(scale) or scale <= 0:
        raise QuadratureError.invalid_scale
    _validate_de(absolute, relative, budget)
    var state = _DEState(scale)
    var step = -scale if to_left else scale
    if a + step == a:
        state.result.status = QuadratureStatus.resolution_limit
        return state.result
    var inner = Array[Float64, 2](fill=0)
    for level in range(18):
        var limit = 6 << level
        var h = ldexp(Float64(1), Int32(-level))
        for k in range(
            -limit + Int(level != 0), limit + 1, 1 if level == 0 else 2
        ):
            if state.result.evaluations == budget:
                return state.result
            var (delta, weight) = _semi_node[table](k, level, h)
            var distance = scale * delta
            var x = step.fma(delta, a)
            if not isfinite(distance) or not isfinite(x):
                raise QuadratureError.arithmetic_failure
            if x == a:
                continue
            var value = f(x)
            var side = Int(k > 0)
            state.add(value, weight, distance, side, Float64(abs(k)) * h)
            if level == 0 and abs(k) == 5:
                inner[side] = 4 * (abs(value) * distance)
        if level == 0:
            for i in range(2):
                if state.last[i] == 6:
                    state.tail[i] = _power_tail(state.tail[i], inner[i])
        if state.finish(absolute, relative):
            break
    return state.result


def exp_sinh(
    f: Some[def(Float64) -> Float64],
    a: Float64 = 0,
    *,
    to_left: Bool = False,
    scale: Float64 = 1,
    absolute_tolerance: Float64 = 1e-12,
    relative_tolerance: Float64 = 1e-12,
    max_evaluations: Int = 24577,
) raises QuadratureError -> QuadratureResult:
    """Integrate from finite a to +infinity, or from -infinity to a.

    Set to_left for the second case. Supply a finite positive distance
    scale. Use tanh_sinh's tolerance and evaluation budget rules. Sample
    strictly inside the chosen half-line, retaining no callback or storage.
    Stop on nonfinite evaluations or overflowing locations or estimates.
    Side effects persist. An unresolved tail can indicate slow decay or
    divergence. Finite probing cannot establish integrability or detect
    features beyond the sampled range. As in tanh_sinh, sampled_zero
    is inconclusive. Check status and vary the scale.
    Linear work in at most 1572865 grid points, O(1) scratch.
    """
    return _semi_de[True](
        f,
        a,
        to_left,
        scale,
        absolute_tolerance,
        relative_tolerance,
        max_evaluations,
    )
