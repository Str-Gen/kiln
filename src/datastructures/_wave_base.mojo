"""Centered-order seeds for real ordinary and modified cylinder functions."""

from std.complex import ComplexSIMD
from std.math import abs, cos, cosh, exp, expm1, log, pi, sin, sinh, sqrt
from ._pi_reduce import _half_cell, _pi_part
from ._special import SpecialFunctionError
from .gamma_functions import log_gamma_delta_ratio


struct _Order(ImplicitlyCopyable):
    """Split the recurrence order as n + u, with u in [-1/2,1/2]."""

    var v: Float64
    var u: Float64
    var n: Int
    var sine: Float64
    var cosine: Float64
    var p: Float64
    var q: Float64
    var difference: Float64
    var correction: Float64

    def __init__(out self, v: Float64) raises SpecialFunctionError:
        # For tiny orders start directly at the signed order. A
        # subnormal sin(pi*v) would lose significant bits before
        # multiplication by an exponentially large companion slope.
        self.v = v if abs(v) < 1e-32 else abs(v)
        var (u, sign) = _pi_part[1](self.v)
        self.u = u
        self.n = Int(self.v - u)
        var (s, c, _) = _half_cell[1](u)
        self.sine = s * sign
        self.cosine = c * sign
        if abs(u) == 0.5:
            var h = Float64(0.56418958354775628695)
            self.p = h * (0.5 if u > 0 else 1.0)
            self.q = h * (1.0 if u > 0 else 0.5)
            self.difference = -h
            self.correction = 4 * u
            return
        if u == 0:
            self.p = 1 / Float64(pi)
            self.q = self.p
            self.difference = -2 * Float64(0.57721566490153286061) / Float64(pi)
            self.correction = 0
            return
        var a = u / s if abs(u) > 1e-10 else 1 / Float64(pi)
        var lo = log_gamma_delta_ratio(1, -u)
        var hi = log_gamma_delta_ratio(1, u)
        self.p = a * exp(lo)
        self.q = a * exp(hi)
        if abs(u) < 1e-9:
            self.difference = -2 * Float64(0.57721566490153286061) / Float64(pi)
        else:
            self.difference = self.q * expm1(lo - hi) / u
        var h = sin((Float64(pi) * 0.5) * u)
        self.correction = 2 * h * (h / u)


def _small_wave[
    modified: Bool, w: Int
](order: _Order, x: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    # 0 < x <= 2. Return Y or exp(x)K at u and x times the adjacent
    # value at u+1. In particular x*Y1 and x*K1 stay finite at tiny x.
    comptime V = SIMD[.float64, w]
    var u = order.u
    var l = log(x) - Float64(0.69314718055994530942)
    var p = V(order.p)
    var q = V(order.q)
    var f = V(order.difference)
    if u == 0:
        f -= (order.p + order.q) * l
    else:
        var z = -u * l
        var t = abs(z).lt(1e-5)
        var denom = t.select(V(1), z)
        var ratio = t.select(V(1) + z * z / 6, sinh(z) / denom)
        f = f * cosh(z) - (order.p + order.q) * l * ratio
        p *= exp(z)
        q *= exp(-z)
    # f represents (p-q)/u without losing the finite limit at u=0.
    var total = f
    comptime if not modified:
        total += order.correction * q
    var adjacent = p
    var step = x * x * Float64(0.25 if modified else -0.25)
    var weight = V(1)
    # For |x|<=2 the factorials already suppress the first
    # omitted term by at least 1/(15!)^2 before polynomial factors.
    # All three denominators share the same order-only reciprocal.
    comptime for k in range(1, 15):
        var d = Float64(k)
        var inverse = 1 / (d * d - u * u)
        f = (f * d + (p + q)) * inverse
        p *= (d + u) * inverse
        q *= (d - u) * inverse
        weight *= step * (1 / d)
        var g = f
        comptime if not modified:
            g += order.correction * q
        total = weight.fma(g, total)
        adjacent = weight.fma(p - d * g, adjacent)
    comptime if modified:
        var scale = exp(x) * Float64(pi)
        return total * (0.5 * scale), adjacent * scale
    else:
        return -total, -2 * adjacent


def _fraction[
    modified: Bool, w: Int
](u: Float64, x: SIMD[.float64, w]) -> Tuple[
    ComplexSIMD[.float64, w], ComplexSIMD[.float64, w], SIMD[.bool, w]
]:
    # Two related continued-fraction sums for the scaled K solution
    # at z=x or its continuation to -ix. Accumulate the product of
    # the growing coefficients and shrinking recurrence directly.
    comptime V = SIMD[.float64, w]
    comptime C = ComplexSIMD[.float64, w]
    var z = C(x, V(0)) if modified else C(V(0), -x)
    var one = C(V(1), V(0))

    @inline(.always)
    def product(a: C, b: C) -> C:
        comptime if modified:
            return C(a.re * b.re, V(0))
        else:
            return a * b

    @inline(.always)
    def invert(a: C) -> C:
        comptime if modified:
            return C(1 / a.re, V(0))
        else:
            var den = 1 / a.squared_norm()
            return C(a.re * den, -a.im * den)

    var c = (0.5 - u) * (0.5 + u)
    var b = (z + one) * Float64(2)
    var inverse = invert(b)
    var delta = inverse
    var f = delta
    var older = one * Float64(0)
    var r = one * c
    var cumulative = r
    var s = one + product(cumulative, delta)
    var done = SIMD[.bool, w](fill=c == 0)
    for k in range(2, 513):
        if done.reduce_and():
            break
        var kf = Float64(k)
        var next_r = (product(b, r) - older * (c / Float64(k - 1))) * (1 / kf)
        older = r
        r = next_r
        cumulative = cumulative + r
        c += 2 * Float64(k - 1)
        b = b + one * Float64(2)
        var previous = inverse
        inverse = invert(b - previous * c)
        delta = product(delta, product(previous, inverse)) * c
        var term = product(delta, cumulative)
        f = f + delta
        s = s + term
        comptime if modified:
            done |= abs(term.re).lt(3e-18) & abs(delta.re).lt(3e-18)
            delta = C(done.select(V(0), delta.re), V(0))
        else:
            done |= term.squared_norm().lt(9e-36) & delta.squared_norm().lt(
                9e-36
            )
            delta = C(done.select(V(0), delta.re), done.select(V(0), delta.im))
    return s, f, done


def _phase[
    w: Int
](u: Float64, x: SIMD[.float64, w], low: SIMD[.float64, w]) -> ComplexSIMD[
    .float64, w
]:
    # Reduce x independently. Subtracting a shift from a very large x
    # before the trigonometric call can remove the entire shift.
    comptime V = SIMD[.float64, w]
    comptime C = ComplexSIMD[.float64, w]
    var rot = C(cos(x), sin(x))
    if low.ne(0).reduce_or():
        rot *= C(cos(low), sin(low))
    var (s, c, _) = _half_cell[1](0.5 * (u + 0.5))
    var scale = Float64(0.79788456080286535588) / sqrt(x)
    return rot * C(c * scale, -s * scale)


def _middle_jy[
    w: Int
](u: Float64, x: SIMD[.float64, w], low: SIMD[.float64, w]) -> Tuple[
    ComplexSIMD[.float64, w], ComplexSIMD[.float64, w], SIMD[.bool, w]
]:
    comptime V = SIMD[.float64, w]
    comptime C = ComplexSIMD[.float64, w]
    var (s, f, done) = _fraction[False, w](u, x)
    var h = _phase[w](u, x, low) / s
    var next_h = h * (C(V(u + 0.5), -x) + f * ((u - 0.5) * (u + 0.5)))
    return h, next_h, done


def _middle_k[
    w: Int
](u: Float64, x: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w], SIMD[.bool, w]
]:
    var (s, f, done) = _fraction[True, w](u, x)
    var a = Float64(1.2533141373155002512) / (sqrt(x) * s.re)
    return a, a * (x + (u + 0.5) + (u - 0.5) * (u + 0.5) * f.re), done


def _large_jy[
    w: Int
](u: Float64, x: SIMD[.float64, w], low: SIMD[.float64, w]) -> Tuple[
    ComplexSIMD[.float64, w], ComplexSIMD[.float64, w]
]:
    # Hankel expansion for |u| <= 1/2, x >= 24. Advance the two
    # adjacent orders together, separating real and imaginary terms.
    comptime V = SIMD[.float64, w]
    comptime C = ComplexSIMD[.float64, w]
    var z = 0.5 / x
    var zz = z * z
    var p = V(1)
    var q = V(0)
    var r = V(1)
    var t = V(0)
    var u2 = u * u
    var v2 = (u + 1) * (u + 1)
    # Backward evaluation pairs consecutive factors of i*z.
    # This leaves four independent real FMA chains.
    comptime for k in range(19, 0, -2):
        var d = Float64(k)
        var odd = (d - 0.5) * (d - 0.5)
        var even = (d + 0.5) * (d + 0.5)
        var c = (u2 - odd) * (1 / d)
        var e = (v2 - odd) * (1 / d)
        var a = zz * (c * (even - u2) * (1 / (d + 1)))
        var b = zz * (e * (even - v2) * (1 / (d + 1)))
        p = a.fma(p, V(1))
        q = a.fma(q, c * z)
        r = b.fma(r, V(1))
        t = b.fma(t, e * z)
    var scale = _phase[w](u, x, low)
    var h = scale * C(p, q)
    var next_h = scale * C(t, -r)
    return h, C(x * next_h.re, x * next_h.im)


def _large_modified[
    second: Bool, w: Int
](v: Float64, x: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    # Exponentially scaled I (alternating coefficients) or K.
    # Require x >= max(24, (v+1)^2/2).
    comptime V = SIMD[.float64, w]
    var scale = Float64(
        1.2533141373155002512 if second else 0.39894228040143267794
    ) / sqrt(x)
    if v == 0.5:
        # The omitted relative exp(-2x) term of scaled I is below
        # 2e-21 throughout this branch. K has the exact finite form.
        return scale, (x + Float64(1 if second else -1)) * scale
    var z = Float64(0.5 if second else -0.5) / x
    var zz = z * z
    var p = V(1)
    var q = V(1)
    var u2 = v * v
    var v2 = (v + 1) * (v + 1)
    # Group two real factors per step, independently for each order.
    comptime for k in range(19, 0, -2):
        var d = Float64(k)
        var odd = (d - 0.5) * (d - 0.5)
        var even = (d + 0.5) * (d + 0.5)
        var c = (u2 - odd) * (1 / d)
        var e = (v2 - odd) * (1 / d)
        var a = zz * (c * (u2 - even) * (1 / (d + 1)))
        var b = zz * (e * (v2 - even) * (1 / (d + 1)))
        p = a.fma(p, z.fma(V(c), V(1)))
        q = b.fma(q, z.fma(V(e), V(1)))
    return p * scale, x * (q * scale)


@fieldwise_init
struct _Seed[w: Int](ImplicitlyCopyable):
    # The second value of each pair is multiplied by x.
    var j: SIMD[.float64, Self.w]
    var j1: SIMD[.float64, Self.w]
    var y: SIMD[.float64, Self.w]
    var y1: SIMD[.float64, Self.w]
    var ok: SIMD[.bool, Self.w]


def _seed[
    modified: Bool, w: Int
](o: _Order, x: SIMD[.float64, w], low: SIMD[.float64, w]) -> _Seed[w]:
    comptime V = SIMD[.float64, w]
    var a = V(0)
    var b = V(0)
    var y = V(0)
    var z = V(0)
    var ok = SIMD[.bool, w](fill=True)
    if abs(o.u) == 0.5:
        # For half-integral orders use the closed forms. The
        # adjacent value follows from x*F_(u+1), without 1/x.
        var shift = o.u + 0.5
        comptime if modified:
            y = Float64(1.2533141373155002512) / sqrt(x)
            z = (x + shift) * y
        else:
            var h = _phase[w](o.u, x, low)
            a = h.re
            y = h.im
            b = x.fma(y, shift * a)
            z = (-x).fma(a, shift * y)
        return {a, b, y, z, ok}
    var small = x.le(2)
    if small.reduce_or():
        y, z = _small_wave[modified, w](o, small.select(x, V(1)))
        if small.reduce_and():
            return {a, b, y, z, ok}
    var large = x.ge(24)
    var middle = ~(large | small)
    if middle.reduce_or():
        var t = middle.select(x, V(8))
        comptime if modified:
            var (c, d, done) = _middle_k[w](o.u, t)
            y = middle.select(c, y)
            z = middle.select(d, z)
            ok &= done | ~middle
        else:
            var (c, d, done) = _middle_jy[w](o.u, t, low)
            a = c.re
            b = d.re
            y = middle.select(c.im, y)
            z = middle.select(d.im, z)
            ok &= done | ~middle
    if large.reduce_or():
        var t = large.select(x, V(24))
        comptime if modified:
            var (c, d) = _large_modified[True, w](o.u, t)
            y = large.select(c, y)
            z = large.select(d, z)
        else:
            var (c, d) = _large_jy[w](o.u, t, low)
            a = large.select(c.re, a)
            b = large.select(d.re, b)
            y = large.select(c.im, y)
            z = large.select(d.im, z)
    return {a, b, y, z, ok}
