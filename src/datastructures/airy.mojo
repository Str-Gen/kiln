"""Real Airy functions and their first derivatives."""

from std.collections import ImmSpan
from std.math import abs, exp, isfinite, pi, sqrt
from ._airy_phase import _huge_airy
from ._special import SpecialFunctionError, _four_way, _special_values
from ._wave_base import _Order
from ._wave_core import _Solution, _evaluate_wave, _exp_factor
from ._binary_scale import _Wide


def _airy_coefficients[offset: Int, derivative: Bool]() -> Array[Float64, 12]:
    # The two independent origin series have degrees 3k and 3k+1.
    # From y''=xy, c_j = c_(j-3) / (j*(j-1)). For the derivative
    # of the first series, factor x^2 out of the first nonzero term.
    var a = Array[Float64, 12](fill=0)
    var c = Float64(1)
    for k in range(12):
        var j = 3 * k + offset
        comptime if derivative and offset == 0:
            j += 3
        if j >= 3:
            c /= Float64(j * (j - 1))
        a[k] = c * Float64(j) if derivative else c
    return a^


def _origin[
    derivative: Bool, w: Int
](second: Bool, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime p = _airy_coefficients[0, derivative]()
    comptime q = _airy_coefficients[1, derivative]()
    var a = Float64(
        0.61492662744600073515 if second else 0.35502805388781723926
    )
    var b = Float64(
        0.44828835735382635791 if second else -0.25881940379280679841
    )
    var x2 = x * x
    var u = _four_way[12, p, w](x2 * x)
    var v = _four_way[12, q, w](x2 * x)
    comptime if derivative:
        return (a * x2).fma(u, b * v)
    else:
        return (b * x).fma(v, a * u)


def _argument[
    w: Int
](a: SIMD[.float64, w], s: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    # 2*a*sqrt(a)/3 plus the rounding residual. At large negative
    # arguments discarding even the last bit changes the phase.
    var p = a * s
    var e = a.fma(s, -p) + (a / (2 * s)) * (-s).fma(s, a)
    var scale = SIMD[.float64, w](Float64(2 / 3))
    var t = p * scale
    var low = (
        p.fma(scale, -t) + e * scale + p * Float64(3.70074341541718846808e-17)
    )
    return t, low


struct _Airy(ImplicitlyCopyable):
    var second: Bool
    var derivative: Bool
    var ordinary: _Solution
    var modified: _Solution

    def __init__(
        out self, second: Bool, derivative: Bool
    ) raises SpecialFunctionError:
        self.second = second
        self.derivative = derivative
        var root = sqrt(Float64(3))
        var order = _Order(Float64(2 / 3) if derivative else Float64(1 / 3))
        # Fold order reflection into the two real coefficients. For
        # positive arguments carry the whole expression scaled until
        # after multiplying by the amplitude.
        var j = Float64(1.5)
        var y = Float64(0.5) * root
        if second:
            j = Float64(0.5 if derivative else -0.5)
            y = -y
        elif not derivative:
            y = -y
        self.ordinary = _Solution(order, j, y, False, False, False, 0, 0)
        var i = Float64(2 if second else 0)
        var k = (
            root if second else Float64(-1 if derivative else 1)
        ) / Float64(pi)
        self.modified = _Solution(order, i, k, False, True, not second, 0, 0)

    def evaluate[
        w: Int
    ](
        self, x: SIMD[.float64, w], base: Int
    ) raises SpecialFunctionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var finite = isfinite(x)
        var a = finite.select(abs(x), V(0))
        var small = a.le(2)
        var huge = x.le(-68719476736.0) & finite
        var beyond = x.ge(110) & finite
        var regular = ~(small | huge | beyond)
        var result = V(0)
        var ok = SIMD[.bool, w](fill=True)
        if small.reduce_or():
            var z = small.select(x, V(0))
            if self.derivative:
                result = _origin[True, w](self.second, z)
            else:
                result = _origin[False, w](self.second, z)
        if regular.reduce_or():
            var b = regular.select(a, V(3))
            var root = sqrt(b)
            var factor = b if self.derivative else root
            var (t, low) = _argument[w](b, root)
            var negative = regular & x.lt(0)
            var positive = regular & x.gt(0)
            if negative.reduce_or():
                var (y, valid) = _evaluate_wave[False, w](self.ordinary, t, low)
                var scale = Float64(
                    0.57735026918962576451 if self.second else 1 / 3
                )
                ok &= valid | ~negative
                result = negative.select((factor * scale) * y, result)
            if positive.reduce_or():
                var t0 = positive.select(t, V(3))
                var (y, valid) = _evaluate_wave[True, w](
                    self.modified, t0, V(0)
                )
                var wide = positive & t0.gt(680)
                var sign = Float64(1 if self.second else -1)
                var m = (factor * Float64(0.57735026918962576451)) * y
                m *= exp(sign * positive.select(low, V(0)))
                var values = m * exp(sign * wide.select(V(0), t0))
                if wide.reduce_or():
                    for i in range(w):
                        if wide[i]:
                            values[i] = (
                                _Wide(m[i]) * _exp_factor(sign * t0[i])
                            ).value()
                ok &= valid | ~positive
                result = positive.select(values, result)
        if huge.reduce_or():
            for i in range(w):
                if huge[i]:
                    result[i] = _huge_airy(a[i], self.second, self.derivative)
        if not (finite & ok & isfinite(result) & ~beyond).reduce_and():
            for i in range(w):
                if not finite[i]:
                    raise SpecialFunctionError.nonfinite_argument(base + i)
                if not ok[i]:
                    raise SpecialFunctionError.convergence_failure(base + i)
                if (beyond[i] and self.second) or not isfinite(result[i]):
                    raise SpecialFunctionError.overflow(base + i)
                if beyond[i] and self.derivative:
                    result[i] = Float64(-0.0)
        return result

    def many[
        w: Int
    ](self, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
        Float64
    ]:
        def block(
            t: SIMD[.float64, w], i: Int
        ) raises SpecialFunctionError {self} -> SIMD[.float64, w]:
            return self.evaluate[w](t, i)

        return _special_values[w](x, block)


def airy_ai(x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate Ai for finite real x.

    Round underflow to a subnormal or zero on the positive tail.
    Report failed convergence. O(1) work and space for fixed precision.
    """
    return _Airy(False, False).evaluate[1](x, 0)


def airy_ai_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply airy_ai to a borrowed span, returning a fresh list.

    Empty gives empty. Report the first failing index. Width is
    1, 2, 4 or 8. O(1+n) work and output with O(width) scratch.
    """
    return _Airy(False, False).many[width](x)


def airy_bi(x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate Bi for finite real x.

    Report overflow on the growing positive tail.
    Report failed convergence. O(1) work and space for fixed precision.
    """
    return _Airy(True, False).evaluate[1](x, 0)


def airy_bi_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply airy_bi to a borrowed span, returning a fresh list.

    Empty gives empty. Report the first failing index. Width is
    1, 2, 4 or 8. O(1+n) work and output with O(width) scratch.
    """
    return _Airy(True, False).many[width](x)


def airy_ai_prime(x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the first derivative of Ai for finite real x.

    Round underflow to a subnormal or zero on the positive tail.
    Report failed convergence. O(1) work and space for fixed precision.
    """
    return _Airy(False, True).evaluate[1](x, 0)


def airy_ai_prime_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply airy_ai_prime to a borrowed span, returning a fresh list.

    Empty gives empty. Report the first failing index. Width is
    1, 2, 4 or 8. O(1+n) work and output with O(width) scratch.
    """
    return _Airy(False, True).many[width](x)


def airy_bi_prime(x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the first derivative of Bi for finite real x.

    Report overflow on the growing positive tail.
    Report failed convergence. O(1) work and space for fixed precision.
    """
    return _Airy(True, True).evaluate[1](x, 0)


def airy_bi_prime_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply airy_bi_prime to a borrowed span, returning a fresh list.

    Empty gives empty. Report the first failing index. Width is
    1, 2, 4 or 8. O(1+n) work and output with O(width) scratch.
    """
    return _Airy(True, True).many[width](x)
