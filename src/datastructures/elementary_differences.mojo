"""Small elementary differences, powers of perturbed inputs and sinh(x)/x."""

from std.collections import ImmSpan
from std.math import exp, expm1, floor, isfinite, log, log1p, sinh, sqrt
from ._probability import _load_tail
from ._special import (
    SpecialFunctionError,
    _special_width,
    _special_values,
    _wide_exp,
)


def _check[
    w: Int
](
    x: SIMD[.float64, w], valid: SIMD[.bool, w], y: SIMD[.float64, w], base: Int
) raises SpecialFunctionError:
    if (isfinite(x) & valid & isfinite(y)).reduce_and():
        return
    for i in range(w):
        if not isfinite(x[i]):
            raise SpecialFunctionError.nonfinite_argument(base + i)
        if not valid[i]:
            raise SpecialFunctionError.domain(base + i)
        if not isfinite(y[i]):
            raise SpecialFunctionError.overflow(base + i)


def _sqrt_diff[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    var y = x / (1 + sqrt(1 + x))
    _check[w](x, x.ge(-1), y, base)
    return y


def sqrt1pm1(x: Float64) raises SpecialFunctionError -> Float64:
    """Return sqrt(1+x)-1 without cancellation for finite x at least -1."""
    return _sqrt_diff[1](x, 0)


def sqrt1pm1_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Evaluate the square-root difference in order on a borrowed span."""
    return _special_values[width](values, _sqrt_diff[width])


def _sinhc[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.float64, w]
    var t = abs(x)
    var small = t.le(0.25)
    var large = t.gt(700)
    var y = V(0)
    if small.reduce_or():
        var z = t * t
        var p = V(1.0 / 6227020800)
        p = p.fma(z, V(1.0 / 39916800))
        p = p.fma(z, V(1.0 / 362880))
        p = p.fma(z, V(1.0 / 5040))
        p = p.fma(z, V(1.0 / 120))
        p = p.fma(z, V(1.0 / 6))
        y = p.fma(z, V(1))
    var ordinary = t.gt(0.25) & t.le(700)
    if ordinary.reduce_or():
        var v = ordinary.select(t, V(1))
        y = ordinary.select(sinh(v) / v, y)
    if large.reduce_or():
        # Divide one factor before multiplying so an overflowing
        # numerator does not erase a representable quotient.
        var v = large.select(t, V(1))
        var half = exp(v * 0.5)
        y = large.select(half * ((0.5 * half) / v), y)
    _check[w](x, t.ge(0), y, base)
    return y


def sinhc(x: Float64) raises SpecialFunctionError -> Float64:
    """Return sinh(x)/x on finite inputs, extended to one at zero."""
    return _sinhc[1](x, 0)


def sinhc_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Return cardinal hyperbolic sine values on a borrowed span."""
    return _special_values[width](values, _sinhc[width])


def _powers[
    w: Int, shift: Bool
](
    x: SIMD[.float64, w], y: SIMD[.float64, w], index: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var base = x
    comptime if shift:
        base = 1 + x
    var a = abs(base)
    var valid = base.ge(0)
    var pole = a.eq(0) & y.lt(0)
    var odd = SIMD[.bool, w](fill=False)
    if not valid.reduce_and():
        odd = base.lt(0) & (y * 0.5).ne(floor(y * 0.5))
        valid |= y.eq(floor(y))
    var result = V(0)
    comptime if shift:
        # Keep the original perturbation when adding one would erase it.
        var near = abs(x).lt(0.5)
        if near.reduce_or():
            result = _wide_exp[w](y * log1p(near.select(x, V(0))))
        if not near.reduce_and():
            var power = a**y
            var tiny = power.lt(2.2250738585072014e-308) & a.gt(0)
            if tiny.reduce_or():
                # The ordinary power can flush a subnormal result.
                power = tiny.select(_wide_exp[w](y * log(a)), power)
            result = near.select(result, power)
        result = odd.select(-result, result)
        result = y.eq(1).select(base, result)
    else:
        var close = abs(a - 1).le(0.5)
        var l = V(0)
        if close.reduce_or():
            l = log1p(a - 1)
        if not close.reduce_and():
            l = close.select(l, log(a))
        var t = y * l
        var near = abs(t).lt(0.5) & (~odd)
        if near.reduce_or():
            result = expm1(near.select(t, V(0)))
        if not near.reduce_and():
            var power = a**y
            result = near.select(result, odd.select(-power, power) - 1)
        result = y.eq(1).select(base - 1, result)
    result = y.eq(0).select(V(1 if shift else 0), result)
    if not (
        isfinite(x) & isfinite(y) & valid & (~pole) & isfinite(result)
    ).reduce_and():
        for i in range(w):
            if not isfinite(x[i]) or not isfinite(y[i]):
                raise SpecialFunctionError.nonfinite_argument(index + i)
            if not valid[i]:
                raise SpecialFunctionError.domain(index + i)
            if pole[i]:
                raise SpecialFunctionError.pole(index + i)
            if not isfinite(result[i]):
                raise SpecialFunctionError.overflow(index + i)
    return result


def _batch[
    width: Int, shift: Bool
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    _special_width[width]()
    if len(x) != len(y):
        raise SpecialFunctionError.length_mismatch()

    def apply(
        a: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {y} -> SIMD[.float64, width]:
        return _powers[width, shift](a, _load_tail[width](y, i), i)

    return _special_values[width](x, apply)


def powm1(x: Float64, y: Float64) raises SpecialFunctionError -> Float64:
    """Compute x**y-1 for finite inputs. Negative x requires integral y."""
    return _powers[1, False](x, y, 0)


def powm1_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Compute paired power differences with zero-based failure indices."""
    return _batch[width, False](x, y)


def pow1p(x: Float64, y: Float64) raises SpecialFunctionError -> Float64:
    """Compute (1+x)**y with the increment preserved near zero."""
    return _powers[1, True](x, y, 0)


def pow1p_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Raise one plus each increment to its paired exponent."""
    return _batch[width, True](x, y)
