"""Inverse error functions from central and complementary probabilities."""

from std.collections import ImmSpan
from std.math import abs, copysign, erf, erfc, exp, inf, isfinite, log
from ._probability import _mills, _normal_log_seed
from ._special import SpecialFunctionError, _special_values


def _central[w: Int](p: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Halley's method for erf(x)-p. Near zero the first term
    # already gives full relative accuracy, including subnormals.
    comptime V = SIMD[.float64, w]
    var c = V(Float64(0.88622692545275801365))
    var start = c * p
    var linear = p.lt(1e-8)
    if linear.reduce_and():
        return start
    var x = start
    for _ in range(3):
        var step = (erf(x) - p) * (c * exp(x * x))
        x -= step / x.fma(step, V(1))
    return linear.select(start, x)


def _small_erfc[w: Int](q: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # z=sqrt(2)*erfc_inv(q). Work in log q so that q/2 need
    # never be rounded to zero. R(z)=Phi(-z)/phi(z) gives the
    # derivative of log(erfc(z/sqrt(2))) as -1/R(z).
    comptime V = SIMD[.float64, w]
    var target = log(q)
    var z = _normal_log_seed[w](target - Float64(0.69314718055994530942))
    for _ in range(3):
        var far = z.ge(8)
        var ratio = V(0)
        var residual = V(0)
        if not far.reduce_and():
            var t = far.select(V(1), z)
            var y = erfc(t * Float64(0.70710678118654752440))
            ratio = (y * Float64(1.25331413731550025121)) * exp(0.5 * t * t)
            residual = log(y) - target
        if far.reduce_or():
            var t = far.select(z, V(8))
            var r = _mills[w](t)
            ratio = far.select(r, ratio)
            var correction = log(r) - Float64(0.22579135264472743236)
            residual = far.select(
                (-0.5 * t).fma(t, -target) + correction, residual
            )
        var step = residual * ratio
        z += step / (1 - 0.5 * residual * z.fma(ratio, V(-1)))
    return z * Float64(0.70710678118654752440)


def _group[
    w: Int, complement: Bool
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.float64, w]
    var transformed = V(1) - x if complement else x
    # Check the supplied coordinate. 1-x can round to an endpoint
    # even when x is an invalid small negative argument.
    var valid = x.ge(0) & x.le(2) if complement else abs(x).le(1)
    if not valid.reduce_and():
        for i in range(w):
            if not isfinite(x[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)
            if not valid[i]:
                raise SpecialFunctionError.domain(base + i)
    var p = abs(transformed)
    var q = min(x, V(2) - x) if complement else V(1) - p
    var central = p.le(0.5)
    var outer = ~central & q.gt(0)
    var value = V(inf[.float64]())
    if central.reduce_or():
        value = central.select(_central[w](central.select(p, V(0))), value)
    if outer.reduce_or():
        value = outer.select(_small_erfc[w](outer.select(q, V(0.25))), value)
    return copysign(value, transformed)


def erf_inv(p: Float64) raises SpecialFunctionError -> Float64:
    """Inverse of erf on finite [-1,1], preserving signed zero.

    Endpoints give signed infinities. Constant time and space, no
    mutation. Reject out-of-range and nonfinite probabilities.
    """
    return _group[1, False](p, 0)


def erfc_inv(q: Float64) raises SpecialFunctionError -> Float64:
    """Inverse of erfc on finite [0,2], with erfc_inv(1)=0.

    Return positive infinity at 0 and negative infinity at 2. Constant
    time and space, no mutation. Reject other and nonfinite inputs.
    """
    return _group[1, True](q, 0)


def erf_inv_many[
    width: Int = 1
](p: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply erf_inv in order using width 1, 2, 4 or 8.

    Borrow without mutation or retention. Report the first failing
    index. Empty returns an empty list. O(1+n) time and owned output,
    O(width) temporary values.
    """
    return _special_values[width](p, _group[width, False])


def erfc_inv_many[
    width: Int = 1
](q: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply erfc_inv with the same batch semantics and costs as erf_inv_many.
    """
    return _special_values[width](q, _group[width, True])
