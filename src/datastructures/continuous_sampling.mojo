"""Engine-injected continuous sampling."""

from std.collections import ImmSpan, Span
from std.math import (
    cos,
    floor,
    frexp,
    hypot,
    isfinite,
    ldexp,
    log,
    sin,
    sqrt,
    tau,
)
from std.sys import simd_width_of
from .random_engines import RandomWordEngine, random_bits


def _unit_uniform[E: RandomWordEngine](mut engine: E) -> Float64:
    return (
        Float64(random_bits[53](engine))
        * 0.00000000000000011102230246251565404236316680908203125
    )


def _open_unit[E: RandomWordEngine](mut engine: E) -> Float64:
    # Each midpoint is exact, including the first and last.
    return (Float64(random_bits[52](engine)) + 0.5) / 4503599627370496


struct TriangleSampler(ImplicitlyCopyable):
    """Triangular law with caller-owned random engine and finite support."""

    var _a: Float64
    var _mode: Float64
    var _c: Float64
    var _width: Float64
    var _split: Float64

    def __init__(out self, a: Float64, mode: Float64, c: Float64) raises:
        """Require finite ordered parameters and finite positive width."""
        var width = c - a
        if not (
            isfinite(a)
            and isfinite(mode)
            and isfinite(c)
            and isfinite(width)
            and a <= mode <= c
            and width > 0
        ):
            raise Error("invalid triangle parameters")
        self._a = a
        self._mode = mode
        self._c = c
        self._width = width
        self._split = (mode - a) / width

    def from_unit(self, u: Float64) raises -> Float64:
        """Map finite u in [0,1] to the inverse CDF in O(1)."""
        if not isfinite(u) or u < 0 or u > 1:
            raise Error("triangle unit input outside [0,1]")
        if u == 0:
            return self._a
        if u == 1:
            return self._c
        if u == self._split:
            return self._mode
        if u < self._split:
            return min(
                self._mode,
                self._a + (self._mode - self._a) * sqrt(u / self._split),
            )
        var right_width = self._c - self._mode
        var ratio = min(1.0, (1 - u) / (right_width / self._width))
        var root = sqrt(ratio)
        if ratio < 0.25:
            return max(self._mode, self._c - right_width * root)
        # Rationalize 1-sqrt(ratio) near the mode, using the probability
        # difference directly so tiny positive variates remain distinguishable.
        var offset = self._width * (u - self._split) / (1 + root)
        return min(self._c, self._mode + offset)

    def sample[E: RandomWordEngine](self, mut engine: E) raises -> Float64:
        """Draw from injected independent uniform engine; only it mutates."""
        return self.from_unit(_unit_uniform(engine))


def _check_knots(knots: ImmSpan[Float64, _]) raises:
    if len(knots) < 2:
        raise Error("at least two knots required")
    for i in range(len(knots) - 1):
        var width = knots[i + 1] - knots[i]
        if not (
            isfinite(knots[i])
            and isfinite(knots[i + 1])
            and isfinite(width)
            and width > 0
        ):
            raise Error(
                "knots must be finite and strictly increasing with finite"
                " widths"
            )


def _check_weights(weights: ImmSpan[Float64, _]) raises:
    var positive = False
    for weight in weights:
        if not isfinite(weight) or weight < 0:
            raise Error("weights must be finite and nonnegative")
        positive = positive or weight > 0
    if not positive:
        raise Error("total density must be positive")


@fieldwise_init
struct _MassPart(ImplicitlyCopyable):
    var coefficient: Float64
    var exponent: Int


def _interval_mass(
    width: Float64, left: Float64, right: Float64 = 0
) -> _MassPart:
    var scale = max(left, right)
    if scale == 0:
        return _MassPart(0, 0)
    var width_parts = frexp(width)
    var weight_parts = frexp(scale)
    var coefficient = (
        width_parts[0] * weight_parts[0] * (1 + min(left, right) / scale)
    )
    var normalized = frexp(coefficient)
    return _MassPart(
        normalized[0],
        Int(width_parts[1]) + Int(weight_parts[1]) + Int(normalized[1]),
    )


def _normalized_masses(parts: List[_MassPart]) raises -> List[Float64]:
    var exponent = Int.min
    for part in parts:
        if part.coefficient > 0:
            exponent = max(exponent, part.exponent)
    var result = List[Float64](capacity=len(parts))
    for part in parts:
        var mass = Float64(0)
        if part.coefficient > 0:
            var power = part.exponent - exponent + 1
            # Below this exponent a normalized coefficient is less than
            # half a subnormal unit. Reject before ldexp's exponent
            # argument could leave its normal range.
            if power < -1074:
                raise Error("positive relative interval mass underflows")
            if power < -1022:
                mass = ldexp(
                    ldexp(part.coefficient, Int32(power + 1022)), Int32(-1022)
                )
            else:
                mass = ldexp(part.coefficient, Int32(power))
            if mass == 0:
                raise Error("positive relative interval mass underflows")
        result.append(mass)
    return result^


struct _PiecewiseMass(Copyable, Movable):
    var _knots: List[Float64]
    var _prefix: List[Float64]
    var _first: Int
    var _last: Int
    var _total: Float64

    def __init__(
        out self, knots: ImmSpan[Float64, _], masses: ImmSpan[Float64, _]
    ) raises:
        self._knots = List[Float64](capacity=len(knots))
        for knot in knots:
            self._knots.append(knot)
        self._prefix = List[Float64](capacity=len(masses) + 1)
        self._prefix.append(0)
        self._first = -1
        self._last = -1
        var total = Float64(0)
        for i in range(len(masses)):
            var next = total + masses[i]
            if masses[i] > 0:
                if next == total:
                    raise Error("positive interval mass lost to rounding")
                if self._first < 0:
                    self._first = i
                self._last = i
            self._prefix.append(next)
            total = next
        if total <= 0 or not isfinite(total):
            raise Error("invalid total interval mass")
        self._total = total

    def locate(self, u: Float64) raises -> Tuple[Int, Float64]:
        if not isfinite(u) or u < 0 or u > 1:
            raise Error("unit input outside [0,1]")
        if self._first == self._last:
            return self._first, u
        if u == 0:
            return self._first, Float64(0)
        if u == 1:
            return self._last, Float64(1)
        var target = u * self._total
        if target >= self._total:
            return self._last, Float64(1)
        var lo = self._first
        var hi = self._last
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if self._prefix[mid + 1] <= target:
                lo = mid + 1
            else:
                hi = mid
        var fraction = (target - self._prefix[lo]) / (
            self._prefix[lo + 1] - self._prefix[lo]
        )
        return lo, min(1.0, max(0.0, fraction))

    def interpolate(self, i: Int, fraction: Float64) -> Float64:
        if fraction == 0:
            return self._knots[i]
        if fraction == 1:
            return self._knots[i + 1]
        var left = self._knots[i]
        var right = self._knots[i + 1]
        if fraction <= 0.5:
            return left + (right - left) * fraction
        return right - (right - left) * (1 - fraction)


struct PiecewiseConstantSampler(Copyable, Movable):
    """Independent continuous draws with constant density on each interval."""

    var _mass: _PiecewiseMass

    def __init__(
        out self, knots: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises:
        """Copy knots and integrate density weights in O(n) time and space.

        Require len(knots)=len(weights)+1, finite ordered knots, finite
        nonnegative weights, and representable positive interval masses.
        """
        if len(knots) < 2 or len(weights) != len(knots) - 1:
            raise Error("piecewise constant shape mismatch")
        _check_knots(knots)
        _check_weights(weights)
        var parts = List[_MassPart](capacity=len(weights))
        for i in range(len(weights)):
            parts.append(_interval_mass(knots[i + 1] - knots[i], weights[i]))
        var masses = _normalized_masses(parts)
        self._mass = _PiecewiseMass(knots, Span(masses))

    def from_unit(self, u: Float64) raises -> Float64:
        """Inverse CDF at finite u in [0,1], O(log n) time, O(1) scratch."""
        var located = self._mass.locate(u)
        return self._mass.interpolate(located[0], located[1])

    def sample[E: RandomWordEngine](self, mut engine: E) raises -> Float64:
        """Consume uniform source words, then inverse transform in O(log n)."""
        return self.from_unit(_unit_uniform(engine))


struct PiecewiseLinearSampler(Copyable, Movable):
    """Owned piecewise linear density with an engine-independent inverse CDF.

    The caller supplies one density per knot. Zero-area intervals are
    skipped, including at a cumulative boundary. Copies own independent
    storage. No input borrow survives construction.
    """

    var _mass: _PiecewiseMass
    var _ends: List[Tuple[Float64, Float64]]

    def __init__(
        out self, knots: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises:
        """Integrate n trapezoids in O(n) time, storage and setup scratch.

        Require at least two finite strictly increasing knots, finite widths
        and matching finite nonnegative weights. Reject zero total density
        and any positive scaled mass that fails to advance the prefix.
        """
        if len(knots) < 2 or len(weights) != len(knots):
            raise Error("piecewise linear shape mismatch")
        _check_knots(knots)
        _check_weights(weights)
        self._ends = List[Tuple[Float64, Float64]](capacity=len(knots) - 1)
        var parts = List[_MassPart](capacity=len(knots) - 1)
        for i in range(len(knots) - 1):
            var a = weights[i]
            var b = weights[i + 1]
            # Omit the factor 1/2 common to every trapezoid.
            parts.append(_interval_mass(knots[i + 1] - knots[i], a, b))
            var scale = max(a, b)
            if scale == 0:
                self._ends.append((Float64(0), Float64(0)))
            else:
                self._ends.append((a / scale, b / scale))
        var masses = _normalized_masses(parts)
        self._mass = _PiecewiseMass(knots, Span(masses))

    def from_unit(self, u: Float64) raises -> Float64:
        """Map finite u in [0,1] in O(log(n+1)) time and O(1) scratch.

        Use the first and last occupied endpoints at zero and one. At an
        internal boundary choose the next occupied interval. No mutation.
        """
        var located = self._mass.locate(u)
        var i = located[0]
        var t = located[1]
        var a = self._ends[i][0]
        var b = self._ends[i][1]
        if t == 0 or t == 1 or a == b:
            return self._mass.interpolate(i, t)

        # Invert from the nearer probability endpoint. A small complement
        # can then be used directly even on a very wide interval.
        var start = self._mass._knots[i]
        var stop = self._mass._knots[i + 1]
        if t > 0.5:
            t = 1 - t
            swap(start, stop)
            swap(a, b)
        var width = stop - start
        if a == 0:
            return start + width * sqrt(t)

        # Rationalize the quadratic root. The radicand is a convex
        # combination of the squared endpoint densities, so cancellation
        # cannot make it negative. One normalized endpoint equals one.
        var root: Float64
        # A subnormal t can make rounding a*a significant even relative
        # to the whole radicand. The scaled hypot keeps both terms.
        if t < ldexp(Float64(1), Int32(-1022)):
            root = hypot(a * sqrt(1 - t), b * sqrt(t))
        else:
            root = sqrt((1 - t) * a * a + t * b * b)
        var factor = (a + b) / (a + root)
        # For a falling density, t * factor may underflow even though
        # the distance measured in the original coordinates is normal.
        if factor <= 1:
            return start + (width * t) * factor
        return start + width * (t * factor)

    def sample[E: RandomWordEngine](self, mut engine: E) raises -> Float64:
        """Draw from the caller's independent uniform words, advancing only engine.

        Expected O(log(n+1)) time for bounded-cost draws, O(1) scratch.
        Source rejection can require unbounded draws.
        """
        return self.from_unit(_unit_uniform(engine))


def _inverse_factorial(n: Int) -> Float64:
    # Called only at compile time for n <= 17, with exact integer products.
    var product = 1
    for i in range(2, n + 1):
        product *= i
    return 1 / Float64(product)


@inline(.always)
def _circle[
    width: Int, //
](unit: SIMD[.float64, width]) -> Tuple[
    SIMD[.float64, width], SIMD[.float64, width]
]:
    """Cosine and sine of a fraction of a turn in [0,1)."""
    # Subtract the nearest quarter turn before converting to radians.
    # This leaves a small polynomial domain and no per-lane sincos calls.
    var turns = 4 * unit
    var q = floor(turns + 0.5)
    var x = (turns - q) * (tau / 4)
    var z = -(x * x)
    # Taylor series through x^17 and x^16 on [-pi/4, pi/4]. Use
    # separate operations so targets without FMA keep SIMD arithmetic.
    comptime top_sin = _inverse_factorial(17)
    comptime top_cos = _inverse_factorial(16)
    var s = SIMD[.float64, width](top_sin)
    var c = SIMD[.float64, width](top_cos)
    comptime for j in range(8):
        comptime k = 2 * (7 - j)
        comptime odd = _inverse_factorial(k + 1)
        comptime even = _inverse_factorial(k)
        s = s * z + odd
        c = c * z + even
    s *= x
    # Undo the rotation in multiples of pi/2. q may also be four.
    var exchange = q.eq(1) | q.eq(3)
    var horizontal = exchange.select(s, c)
    var vertical = exchange.select(c, s)
    return (
        (q.eq(1) | q.eq(2)).select(-horizontal, horizontal),
        (q.eq(2) | q.eq(3)).select(-vertical, vertical),
    )


def _pair_block(width: Int) -> Int:
    # Unroll one register at a time even for a wider requested vector.
    var lanes = max(1, min(width, simd_width_of[Float64]()))
    return lanes if width % lanes == 0 else 1


# Share the transform across output dimensions with the same engine and width.
@inline(.never)
def _normal_pairs[
    E: RandomWordEngine, //, width: Int
](mut engine: E) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
    """One Box–Muller pair per lane, with the same word order at every width."""
    var radial = SIMD[.float64, width](0)
    var angle = SIMD[.float64, width](0)
    comptime block = _pair_block(width)
    for index in range(0, width, block):
        comptime for lane in range(block):
            var k = index + lane
            # The 52-bit midpoints lie strictly inside (0, 1). In particular
            # neither log(0) nor an all-zero radius is possible.
            radial[k] = _open_unit(engine)
            angle[k] = _unit_uniform(engine)
    var radii = sqrt(-2 * log(radial))
    comptime if width == 1:
        angle *= tau
        return radii * cos(angle), radii * sin(angle)
    else:
        var circle = _circle(angle)
        return radii * circle[0], radii * circle[1]


def sample_unit_sphere[
    E: RandomWordEngine, //, dimension: Int, width: Int = 1
](mut engine: E) -> Array[Float64, dimension]:
    """Draw a uniform direction in a positive number of dimensions.

    Only the caller's independent uniform engine advances. Return an owned
    array. Width is a power of two counting normal pairs per SIMD block.
    Expected O(dimension) work, O(width) scratch and O(dimension) output.
    Rejection inside random_bits can require unbounded source draws.
    """
    comptime assert dimension > 0, "sphere dimension must be positive"
    comptime assert (
        width > 0 and (width & (width - 1)) == 0
    ), "sphere width must be a positive power of two"
    var result = Array[Float64, dimension](fill=0)
    comptime if dimension == 1:
        result[0] = 1.0 if random_bits[1](engine) == 0 else -1.0
    elif dimension == 2 or dimension == 3:
        var radius = Float64(1)
        comptime if dimension == 3:
            # Equal-height bands have equal area on the 3D unit sphere.
            var z = 2 * _unit_uniform(engine) - 1
            result[2] = z
            radius = sqrt((1 - z) * (1 + z))
        var angle = _unit_uniform(engine) * tau
        result[0] = radius * cos(angle)
        result[1] = radius * sin(angle)
    else:
        comptime end = dimension - dimension % (2 * width)
        comptime if end > 0:
            for i in range(0, end, 2 * width):
                var pair = _normal_pairs[width](engine)
                comptime block = _pair_block(width)
                for index in range(0, width, block):
                    comptime for lane in range(block):
                        var k = index + lane
                        result[i + 2 * k] = pair[0][k]
                        result[i + 2 * k + 1] = pair[1][k]
        comptime if end < dimension:
            for i in range(end, dimension, 2):
                var pair = _normal_pairs[1](engine)
                result[i] = pair[0]
                if i + 1 < dimension:
                    result[i + 1] = pair[1]
        # At least one complete pair is present. Each radius lies between
        # 2^-26 and 9 on the midpoint grid, so direct squares are safe.
        var squared = Float64(0)
        for x in result:
            squared += x * x
        var inverse = 1 / sqrt(squared)
        for i in range(dimension):
            result[i] *= inverse
    return result^
