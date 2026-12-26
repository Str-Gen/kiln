"""Owen's T integral for a centered bivariate normal wedge."""

from std.builtin.globals import global_constant
from std.collections import ImmSpan
from std.math import abs, atan, copysign, erfc, exp, isfinite
from ._compensated import _LaneTotals
from ._probability import _load_tail, _mills
from ._special import SpecialFunctionError, _special_width
from .quadrature import _gauss_table


def _normal[w: Int](h: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # h >=0, possibly infinite after a product.
    comptime V = SIMD[.float64, w]
    var low = h.lt(8)
    var high = h.ge(8) & h.lt(39)
    var p = V(0)
    if low.reduce_or():
        var z = low.select(h, V(0))
        p = low.select(0.5 * erfc(z * Float64(0.70710678118654752440)), p)
    if high.reduce_or():
        var z = high.select(h, V(8))
        var factor = _mills[w](z) * Float64(0.39894228040143267794)
        p = high.select(_scaled_density[w](z, factor, V(1)), p)
    return p


def _scaled_density[
    w: Int
](h: SIMD[.float64, w], scale: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # Preserve the exponent low bits and defer subnormal rounding.
    var quarter = -0.25 * h
    var exponent = quarter * h
    var residue = quarter.fma(h, -exponent)
    var r = exp(exponent)
    var s = scale.fma(2 * residue, scale)
    return b.lt(1e-120).select(((s * r) * r) * b, ((s * b) * r) * r)


def _wedge_factor[
    w: Int, order: Int
](h: SIMD[.float64, w], a: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w]
]:
    # h in [0,39], a in [0,1]. Change variables t=b*u. The
    # excluded integrand when h*t>11 is suppressed by exp(-60.5).
    comptime V = SIMD[.float64, w]
    comptime table = _gauss_table[order]()
    ref nodes = global_constant[table]()
    var b = min(a, V(11) / max(h, V(1)))
    var z = h * b
    var integral = _LaneTotals[w]()
    for j in range(order):
        var u = 0.5 * (1 + nodes[j])
        var t = b * u
        var v = z * u
        var f = exp((-0.5 * v) * v) / t.fma(t, V(1))
        integral.add(f * nodes[order + j])
    var scale = (integral.sums + integral.carry) * Float64(
        0.079577471545947667884
    )
    return scale, b


def _integral[
    w: Int, order: Int
](h: SIMD[.float64, w], a: SIMD[.float64, w]) -> SIMD[.float64, w]:
    var (scale, b) = _wedge_factor[w, order](h, a)
    return _scaled_density[w](h, scale, b)


def _owens[
    w: Int
](
    height: SIMD[.float64, w], slope: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var valid = isfinite(height) & isfinite(slope)
    if not valid.reduce_and():
        for j in range(w):
            if not valid[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
    var h = abs(height)
    var a = abs(slope)
    var swap = a.gt(1)
    var one = a.eq(1)
    var alive = h.lt(39) & h.gt(0) & a.gt(0)
    var result = V(0)
    if h.eq(0).reduce_or():
        result = h.eq(0).select(
            atan(a) * Float64(0.15915494309189533577), result
        )
    if not alive.reduce_or():
        return copysign(result, slope)
    var v = h * a
    var b = swap.select(V(1) / max(a, V(1)), a)
    var z = swap.select(v, h)
    # After u=h*t, 1/(1+(u/h)^2) decreases. The fraction beyond
    # h*a is bounded by the half-normal probability mass there.
    var saturated = v.ge(8.5)
    # For 0<=t<=a, the relative integrand loss from the origin
    # is bounded by t^2+(ht)^2/2. Integrating divides this by three.
    var tiny = alive & a.le(1e-8) & v.le(1e-8)
    var need = alive & ~one & ~saturated & ~tiny
    var area = V(0)
    var direct = V(0)
    if tiny.reduce_or():
        var z0 = tiny.select(h, V(0))
        direct = _scaled_density[w](z0, V(Float64(0.15915494309189533577)), a)
        if tiny.reduce_and():
            return copysign(direct, slope)
    if need.reduce_or():
        z = need.select(z, V(0))
        b = need.select(b, V(0))
        if (z * b).le(4).reduce_and():
            area = _integral[w, 16](z, b)
        else:
            area = _integral[w, 32](z, b)
    if (alive & (swap | one | saturated)).reduce_or():
        var p = _normal[w](h)
        if (alive & swap & ~saturated).reduce_or():
            var q = _normal[w](v)
            # T(h,a)+T(ah,1/a)=(p+q)/2-p*q.
            var reflected = (0.5 * (p + q) - p * q) - area
            area = swap.select(reflected, area)
        area = one.select(0.5 * (p * (V(1) - p)), area)
        area = saturated.select(0.5 * p, area)
    return copysign(alive.select(tiny.select(direct, area), result), slope)


def owens_t(h: Float64, a: Float64) raises SpecialFunctionError -> Float64:
    """Owen's T(h,a), even in h and odd in a.

    Require finite arguments. Zero slope gives signed zero and zero
    height gives atan(a)/(2*pi). Tiny tails may round to zero. At most
    32 quadrature nodes. Constant time and space, no mutation.
    """
    return _owens[1](h, a, 0)


def owens_t_many[
    width: Int = 1
](
    h: ImmSpan[Float64, _], a: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Evaluate equal length spans with width 1, 2, 4 or 8, in order.

    Borrow without mutation or retention. Empty gives an empty list.
    Shape errors precede the first nonfinite pair. O(1+n) time and
    owned output, O(width) temporary values.
    """
    _special_width[width]()
    if len(h) != len(a):
        raise SpecialFunctionError.length_mismatch()
    var result = List[Float64](length=len(h), fill=0)
    for i in range(0, len(h), width):
        var value = _owens[width](
            _load_tail[width](h, i), _load_tail[width](a, i), i
        )
        if len(h) - i >= width:
            # SAFETY: exactly width live slots remain in this group.
            result.unsafe_ptr().unsafe_store[width=width](i, value)
        else:
            for j in range(len(h) - i):
                result[i + j] = value[j]
    return result^
