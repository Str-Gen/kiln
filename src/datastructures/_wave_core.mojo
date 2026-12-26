"""Ordered recurrence, normalization and checked real cylinder solutions."""

from std.collections import ImmSpan
from std.math import abs, exp, isfinite, pi, round, sqrt
from ._special import SpecialFunctionError, _special_values
from ._wave_base import _Order, _large_modified, _seed
from ._binary_scale import _Wide
from ._wave_limits import _limit_value


def _ratio[
    modified: Bool, w: Int
](v: Float64, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # x times the ratio of adjacent recessive solutions. Truncate
    # a backward recurrence well beyond the transition region.
    var largest = x.reduce_max()
    var depth = 24
    comptime if modified:
        depth += Int(sqrt(60 * largest + v * v) - v)
    else:
        if largest > 0.5 * v and largest > 2:
            depth += 24 + Int(4 * sqrt(v))
    var xx = x * x
    var t = SIMD[.float64, w](0)
    for k in range(depth, 0, -1):
        var a = 2 * (v + Float64(k))
        comptime if modified:
            t = xx / (a + t)
        else:
            t = xx / (a - t)
    return t


def _exp_factor(x: Float64) -> _Wide:
    # Split exp(x) into a normal fraction and a separate exponent.
    if abs(x) > 1e7:
        return _Wide(1, 10000000 if x > 0 else -10000000)
    var n = round(x * Float64(1.44269504088896340736))
    var r = (-n).fma(Float64(0.69314718055994530942), x) - n * Float64(
        2.31904681384629961549e-17
    )
    return _Wide(exp(r), Int(n))


@fieldwise_init
struct _Solution(ImplicitlyCopyable):
    var order: _Order
    var a: Float64
    var b: Float64
    var derivative: Bool
    var scaled: Bool
    var second_scale: Bool
    var a_shift: Int
    var b_shift: Int


@inline(.never)
def _rotate[
    modified: Bool
](o: _Order, a: Float64, b: Float64, reflected: Bool) -> Tuple[_Wide, _Wide]:
    # The reflected coefficients need not themselves fit binary64.
    var p = _Wide(a)
    var q = _Wide(b)
    if not reflected:
        return p, q
    var t = _Wide(o.sine)
    comptime if modified:
        return p, q + p * t * _Wide(2 / Float64(pi))
    else:
        var c = _Wide(o.cosine)
        return p * c + q * t, q * c + p * _Wide(-o.sine)


def _wide_slope[plus: Bool](v: Float64, x: _Wide, y: _Wide, z: _Wide) -> _Wide:
    return (_Wide(v) * y + _Wide(1.0 if plus else -1.0) * z) / x


@inline(.never)
def _repair_wave[
    modified: Bool
](s: _Solution, x: Float64, y: Float64, z: Float64, r: Float64) -> Float64:
    # A dominant solution or its x-weighted neighbor can overflow
    # even when the requested value and slope are both representable.
    var o = s.order
    var t = _Wide(x)
    var p = _Wide(y)
    var q = _Wide(z)
    var sign = _Wide(1.0 if modified else -1.0)
    for k in range(1, o.n + 1):
        var next_p = q / t
        q = _Wide(2 * (o.u + Float64(k))) * next_p + sign * t * p
        p = next_p
    var ratio = _Wide(r) if x >= 1e-120 else t * t / _Wide(2 * (o.v + 1))
    var primary = _Wide(1 if modified else 2 / Float64(pi)) / (
        ratio * p + sign * q
    )
    if s.derivative:
        primary = _wide_slope[modified](o.v, t, primary, ratio * primary)
        p = _wide_slope[False](o.v, t, p, q)
    comptime if modified:
        if not s.scaled:
            primary = primary * _exp_factor(x)
            p = p * _exp_factor(-x)
        elif not s.second_scale and s.b != 0:
            p = p * _exp_factor(-2 * x)
    var result = _Wide(s.a, s.a_shift) * primary + _Wide(s.b, s.b_shift) * p
    if (
        x <= 1
        and (result.exponent == 1024 or result.exponent == 1025)
        and s.a_shift == 0
        and s.b_shift == 0
        and abs(s.a) <= 1
        and abs(s.b) <= 1
    ):
        return _limit_value[modified](
            result, o.v, x, s.a, s.b, s.derivative, s.scaled, s.second_scale
        )
    return result.value()


@inline(.never)
def _finish_large[
    modified: Bool
](s: _Solution, x: Float64, a: Float64, b: Float64) -> Float64:
    var p = _Wide(s.a, s.a_shift) * _Wide(a)
    var q = _Wide(s.b, s.b_shift) * _Wide(b)
    comptime if modified:
        if not s.scaled:
            p = p * _exp_factor(x)
            q = q * _exp_factor(-x)
        elif not s.second_scale and s.b != 0:
            q = q * _exp_factor(-2 * x)
    return (p + q).value()


def _evaluate_wave[
    modified: Bool, w: Int
](s: _Solution, x: SIMD[.float64, w], low: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.bool, w]
]:
    # x > 0. For the oscillatory case the caller may supply the low
    # part of a compensated angle; only the phase needs this residual.
    comptime V = SIMD[.float64, w]
    var o = s.order
    var u = o.u
    var v = o.v
    var a = V(0)
    var b = V(0)
    var y = V(0)
    var z = V(0)
    var ok = SIMD[.bool, w](fill=True)
    var repair = SIMD[.bool, w](fill=False)
    var seed_y = V(0)
    var seed_z = V(0)
    var r = V(0)
    var direct = SIMD[.bool, w](fill=False)
    comptime if modified:
        # Limit the asymptotic expansion to decreasing initial terms.
        direct = x.ge(max(24.0, 0.5 * (v + 1) * (v + 1)))
        if direct.reduce_or():
            var t = direct.select(x, V(max(24.0, 0.5 * (v + 1) * (v + 1))))
            if s.a != 0:
                a, b = _large_modified[False, w](v, t)
            if s.b != 0:
                y, z = _large_modified[True, w](v, t)
    if not direct.reduce_and():
        var t = direct.select(V(1), x)
        var base = _seed[modified, w](o, t, low)
        ok = base.ok | direct
        seed_y = base.y
        seed_z = base.y1
        var p = seed_y
        var q = seed_z
        var j = base.j
        var j1 = base.j1
        var backward = t.le(max(v, 2.0))
        comptime if modified:
            backward = ~direct
        var forward = s.a != 0 and not backward.reduce_and()
        for k in range(1, o.n + 1):
            var c = V(2 * (u + Float64(k)))
            var next_p = q / t
            comptime if modified:
                q = c.fma(next_p, t * p)
            else:
                q = c.fma(next_p, -(t * p))
                if forward:
                    var next_j = j1 / t
                    j1 = c.fma(next_j, -(t * j))
                    j = next_j
            p = next_p
        repair = (
            t.lt(1e-120)
            | abs(p).gt(1e270)
            | abs(q).gt(1e270)
            | ~isfinite(p)
            | ~isfinite(q)
        ) & ~direct
        y = direct.select(y, p)
        z = direct.select(z, q)
        if s.a != 0:
            if backward.reduce_or():
                var safe = backward.select(t, V(0))
                r = _ratio[modified, w](v, safe)
                var normal: V
                comptime if modified:
                    normal = 1 / r.fma(p, q)
                else:
                    normal = Float64(2 / Float64(pi)) / r.fma(p, -q)
                j = backward.select(normal, j)
                j1 = backward.select(normal * r, j1)
            a = direct.select(a, j)
            b = direct.select(b, j1)
    if s.derivative:
        comptime if modified:
            a = V(v).fma(a, b) / x
        else:
            a = V(v).fma(a, -b) / x
        if s.b != 0:
            y = V(v).fma(y, -z) / x
            repair |= ~isfinite(y) | abs(y).gt(1.797693134e308)
        else:
            # At tiny x the discarded derivative can overflow even
            # while the requested first solution is representable.
            y = V(0)
    var p = a
    var q = y
    var wide = SIMD[.bool, w](fill=False)
    comptime if modified:
        if not s.scaled:
            wide = x.gt(680)
            var factor = exp(wide.select(V(0), x))
            p *= factor
            q /= factor
        elif not s.second_scale and s.b != 0:
            wide = x.gt(340)
            q *= exp(wide.select(V(0), -2 * x))
    var result = s.a * p + s.b * q
    if s.a_shift != 0 or s.b_shift != 0:
        wide = SIMD[.bool, w](fill=True)
    if (repair | wide).reduce_or():
        for k in range(w):
            if repair[k]:
                result[k] = _repair_wave[modified](
                    s, x[k], seed_y[k], seed_z[k], r[k]
                )
            elif wide[k]:
                result[k] = _finish_large[modified](s, x[k], a[k], y[k])
    return result, ok


struct _Cylinder[modified: Bool](ImplicitlyCopyable):
    var solution: _Solution
    var first: Bool
    var parity: Float64
    var at_zero: Float64
    var pole: Bool

    def __init__(
        out self,
        v: Float64,
        a: Float64,
        b: Float64,
        *,
        derivative: Bool = False,
        scaled: Bool = False,
        second_scale: Bool = False,
        first: Bool = False,
    ) raises SpecialFunctionError:
        if not isfinite(v) or not isfinite(a) or not isfinite(b):
            raise SpecialFunctionError.nonfinite_argument(0)
        if abs(v) > 1024:
            raise SpecialFunctionError.domain(0)
        var o = _Order(v)
        self.first = first
        self.parity = o.cosine * Float64(-1 if derivative else 1)
        self.pole = (
            not first
            or (v < 0 and o.u != 0)
            or (derivative and v > 0 and v < 1)
        )
        var at_zero = Float64(v == 0)
        if derivative:
            at_zero = 0.5 if o.v == 1 else 0
        var p = a
        var q = b
        var ea = 0
        var eb = 0
        var reflected = v < 0 and o.v > 0
        if (
            abs(a) > 1e240
            or abs(b) > 1e240
            or (a != 0 and abs(a) < 1e-240)
            or (b != 0 and abs(b) < 1e-240)
        ):
            var (wa, wb) = _rotate[Self.modified](o, a, b, reflected)
            p = wa.fraction
            q = wb.fraction
            ea = wa.exponent
            eb = wb.exponent
        elif reflected:
            comptime if Self.modified:
                q += a * (2 / Float64(pi)) * o.sine
            else:
                p = a * o.cosine + b * o.sine
                q = b * o.cosine - a * o.sine
        self.at_zero = p * at_zero
        self.solution = _Solution(
            o, p, q, derivative, scaled, second_scale, ea, eb
        )

    def evaluate[
        w: Int
    ](
        self, x: SIMD[.float64, w], base: Int
    ) raises SpecialFunctionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var finite = isfinite(x)
        var nonzero = x.ne(0)
        var valid = x.ge(0)
        if self.first and self.solution.order.u == 0:
            valid = finite
        var z = (finite & valid & nonzero).select(abs(x), V(1))
        var (y, ok) = _evaluate_wave[Self.modified, w](self.solution, z, V(0))
        y = x.lt(0).select(self.parity * y, y)
        y = nonzero.select(y, V(self.at_zero))
        if self.pole:
            valid &= nonzero
        if not (finite & valid & ok & isfinite(y)).reduce_and():
            for i in range(w):
                if not finite[i]:
                    raise SpecialFunctionError.nonfinite_argument(base + i)
                if not valid[i]:
                    if not nonzero[i]:
                        raise SpecialFunctionError.pole(base + i)
                    raise SpecialFunctionError.domain(base + i)
                if not ok[i]:
                    raise SpecialFunctionError.convergence_failure(base + i)
                if not isfinite(y[i]):
                    raise SpecialFunctionError.overflow(base + i)
        return y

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
