"""Complex spherical harmonics with a normalized latitude recurrence."""

from std.collections import ImmSpan
from std.complex import ComplexFloat64, ComplexSIMD
from std.math import abs, cos, sin, isfinite, pi, sqrt
from ._special import SpecialFunctionError, _special_width
from ._binary_scale import _Wide
from .three_term import (
    _at_endpoint,
    _degree,
    _EndpointRecurrence,
    _repair,
    RecurrenceStep,
)


@fieldwise_init
struct _Latitude(_EndpointRecurrence):
    var m: Int
    comptime symmetric = True

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        var j = Float64(k + self.m)
        var g = Float64(k + 2 * self.m)
        var a = 2 * j - 1
        var d = sqrt((Float64(k) * g) * (a / (a + 2)))
        return a, g, d

    def coefficients(self, k: Int) -> RecurrenceStep:
        var (a, g, d) = self.endpoint(k)
        var previous = Float64(0)
        if k > 1:
            previous = sqrt((Float64(k - 1) * (g - 1)) * (a / (a - 2)))
        return RecurrenceStep(a, 0, previous, d)


@inline(.never)
def _phase_power(m: Int, x: Float64) -> ComplexFloat64:
    # m*x overflowed. Exponentiate the unit complex number instead.
    var a = ComplexFloat64(cos(x), sin(x))
    var result = ComplexFloat64(1)
    var k = abs(m)
    while k:
        if k & 1:
            result = result * a
        k >>= 1
        a = a * a
    return ComplexFloat64(result.re, -result.im if m < 0 else result.im)


def _phase[w: Int](m: Int, phi: SIMD[.float64, w]) -> ComplexSIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    if m == 0:
        return ComplexSIMD[.float64, w](V(1), V(0))
    var high = phi * Float64(m)
    var ok = isfinite(high)
    high = ok.select(high, V(0))
    var re = cos(high)
    var im = sin(high)
    if abs(m) > 1:
        # Keep the low part of m*phi. Rounding the product first
        # can lose the entire phase for large azimuths.
        var low = ok.select(phi, V(0)).fma(V(Float64(m)), -high)
        var c = cos(low)
        var s = sin(low)
        var orig = re
        re = c.fma(orig, -s * im)
        im = c.fma(im, s * orig)
        if not ok.reduce_and():
            for j in range(w):
                if not ok[j]:
                    var fixed = _phase_power(m, phi[j])
                    re[j] = fixed.re
                    im[j] = fixed.im
    return ComplexSIMD[.float64, w](re, im)


@inline(.never)
def _recover(family: _Latitude, count: Int, s: Float64, x: Float64) -> Float64:
    var factor = _Wide(0.5 / sqrt(Float64(pi)))
    for k in range(1, family.m + 1):
        factor = factor * _Wide(-s) * _Wide(sqrt(1 + 0.5 / Float64(k)))
    return _repair(family, count, x, 0, factor)


def _diagonal(n: Int, m: Int) -> Float64:
    # The normalization of the sectoral harmonic depends on
    # order alone. Reuse it for every point of the batch.
    var factor = 0.5 / sqrt(Float64(pi))
    if m >= -n and m <= n:
        for j in range(1, abs(m) + 1):
            factor *= sqrt(1 + 0.5 / Float64(j))
    return factor


def _latitude[
    w: Int
](n: Int, h: Int, factor: Float64, theta: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.float64, w]
    var family = _Latitude(h)
    var count = n - h
    var x = cos(theta)
    var s = sin(theta)
    var initial = V(factor)
    var power = -s
    var e = h
    while e:
        if e & 1:
            initial *= power
        power *= power
        e >>= 1
    var p = initial
    var close = abs(x).ge(0.9990234375)
    if not close.reduce_and():
        var q = V(0)
        for k in range(1, count + 1):
            var c = family.coefficients(k)
            var y = (x * c.linear).fma(p, -q * c.previous) / c.divisor
            q = p
            p = y
    if close.reduce_or():
        # Form abs(cos(theta))−1 by half angles even when the
        # rounded cosine is exactly ±1.
        var a = theta * 0.5
        var r = x.lt(0).select(cos(a), sin(a))
        var t = close.select(-2 * r * r, V(0))
        var y = _at_endpoint[w](family, count, t, initial)
        if count % 2:
            y = x.lt(0).select(-y, y)
        p = close.select(y, p)
    var repair = ~isfinite(p) | (abs(initial).lt(1e-240) & s.ne(0))
    if repair.reduce_or():
        for j in range(w):
            if repair[j]:
                p[j] = _recover(family, count, s[j], x[j])
    return p


def _harmonic[
    w: Int
](
    n: Int,
    m: Int,
    factor: Float64,
    theta: SIMD[.float64, w],
    phi: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> ComplexSIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var valid = isfinite(theta) & isfinite(phi)
    if m < -n or m > n:
        if not valid.reduce_and():
            for j in range(w):
                if not valid[j]:
                    raise SpecialFunctionError.nonfinite_argument(base + j)
        return ComplexSIMD[.float64, w](V(0), V(0))
    var amplitude = _latitude[w](n, abs(m), factor, valid.select(theta, V(0)))
    if m < 0 and m % 2 != 0:
        amplitude = -amplitude
    var phase = _phase[w](m, valid.select(phi, V(0)))
    var re = amplitude * phase.re
    var im = amplitude * phase.im
    if not (valid & isfinite(re) & isfinite(im)).reduce_and():
        for j in range(w):
            if not valid[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if not isfinite(re[j]) or not isfinite(im[j]):
                raise SpecialFunctionError.overflow(base + j)
    return ComplexSIMD[.float64, w](re, im)


def spherical_harmonic(
    n: Int, m: Int, theta: Float64, phi: Float64
) raises SpecialFunctionError -> ComplexFloat64:
    """Return orthonormal complex Y_n^m(theta,phi) with Condon–Shortley phase.

    Use 0 <= n < 2^31 and finite polar and azimuthal angles in
    radians. Continue outside [0,pi] with the sign of sin(theta).
    Orders with |m|>n give zero. Y_0^0 is 1/sqrt(4 pi). No mutation.
    O(n+1) work and O(1) space.
    """
    _degree(n)
    return _harmonic[1](n, m, _diagonal(n, m), theta, phi, 0)


def spherical_harmonic_many[
    width: Int = 1
](
    n: Int, m: Int, theta: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[ComplexFloat64]:
    """Evaluate spherical_harmonic on k pairs of borrowed angles.

    Check n then equal lengths even for empty input. Return k owned
    values in order, or report the earliest failing pair. Use width
    1, 2, 4 or 8. O(1+k(n+1)) work and O(width) scratch. No mutation
    or retained reference.
    """
    _degree(n)
    _special_width[width]()
    if len(theta) != len(phi):
        raise SpecialFunctionError.length_mismatch()
    var result = List[ComplexFloat64](capacity=len(theta))
    if not len(theta):
        return result^
    var factor = _diagonal(n, m)
    var a = theta.unsafe_ptr()
    var b = phi.unsafe_ptr()
    comptime block = 1 if width == 1 else min(16, width * 4)
    var i = 0
    while i <= len(theta) - block:
        # SAFETY: both spans contain every lane of this group.
        var t = a.unsafe_load[width=block](i)
        var p = b.unsafe_load[width=block](i)
        var y = _harmonic[block](n, m, factor, t, p, i)
        comptime for j in range(block):
            result.append(ComplexFloat64(y.re[j], y.im[j]))
        i += block
    if i < len(theta):
        var t = SIMD[.float64, block](theta[i])
        var p = SIMD[.float64, block](phi[i])
        for j in range(1, len(theta) - i):
            t[j] = theta[i + j]
            p[j] = phi[i + j]
        var y = _harmonic[block](n, m, factor, t, p, i)
        for j in range(len(theta) - i):
            result.append(ComplexFloat64(y.re[j], y.im[j]))
    return result^
