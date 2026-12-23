"""Engine-injected continuous sampling."""

from std.math import isfinite, sqrt, frexp, ldexp
from std.collections import ImmSpan, Span
from .random_engines import RandomWordEngine, random_bits


def _unit_uniform[E: RandomWordEngine](mut engine: E) -> Float64:
    return (
        Float64(random_bits[53](engine))
        * 0.00000000000000011102230246251565404236316680908203125
    )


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
