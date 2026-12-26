"""Log gamma with sign and positive-domain ratios retaining small offsets."""

from std.collections import ImmSpan
from std.math import floor, isfinite, lgamma, log, log1p, pi, sin
from std.sys import size_of
from ._binary_scale import _rescale
from ._float_pair import _FloatPair
from ._special import (
    SpecialFunctionError,
    _special_width,
    _check_real,
    _real_domain,
    _stirling_coefficient,
    _stirling_correction,
    _wide_exp,
)


@fieldwise_init
struct SignedLogGamma(Copyable, Movable):
    """Owned log of the absolute value and sign (+1 or -1)."""

    var log_abs: Float64
    var sign: Int


def _positive_large[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # x >= 8. Separate the logarithmic factor to keep a representable
    # value when x*log(x) would overflow before subtracting x.
    comptime V = SIMD[.float64, w]
    var rest = V(Float64(0.41893853320467274178)) + _stirling_correction[w](
        V(1) / x
    )
    return (x - 0.5).fma(log(x) - 1, rest)


@always_inline
def _signed_group[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> Tuple[
    SIMD[.float64, w], SIMD[.int, w]
]:
    if x.ge(8).reduce_and():
        var logs = _positive_large[w](x)
        _check_real[w](x, isfinite(x), logs, base)
        return logs, SIMD[.int, w](1)
    return _signed_small[w](x, base)


def _signed_small[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> Tuple[
    SIMD[.float64, w], SIMD[.int, w]
]:
    comptime V = SIMD[.float64, w]
    var valid = _real_domain[w](x)
    var z = valid.select(x, V(1))
    var result: V
    if z.le(-0.5).reduce_and():
        # Reflection gives a positive argument.
        # Reduce before multiplying by pi, even one ulp from a pole.
        var u = -z
        var f = u - floor(u)
        var r = f.gt(0.5).select(V(1) - f, f)
        var reflected = Float64(1.14472988584940017414) - log(
            sin(Float64(pi) * r)
        )
        result = reflected - _positive_log[w](V(1) + u)
    else:
        # Use the stdlib for groups that straddle zero or include
        # small positive values, in particular both positive zeros.
        result = lgamma(z)
    _check_real[w](x, valid, result, base)
    # Between poles Gamma(-a) is negative iff floor(a) is even.
    # All negative nonintegral binary64 arguments have |x| < 2^52.
    var a = abs(z)
    var even = floor(a).eq(2 * floor(a * 0.5))
    var sign = (z.lt(0) & even).select(SIMD[.int, w](-1), SIMD[.int, w](1))
    return result, sign


def signed_log_gamma(x: Float64) raises SpecialFunctionError -> SignedLogGamma:
    """Return log|Gamma(x)| and its sign without forming the magnitude.

    Reject nonfinite inputs, nonpositive integers and a logarithm
    outside Float64. Constant work and storage.
    """
    var (value, sign) = _signed_group[1](x, 0)
    return SignedLogGamma(value, Int(sign))


def signed_log_gamma_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[SignedLogGamma]:
    """Map signed_log_gamma over borrowed input in order.

    Width 1, 2, 4 or 8. Empty gives an empty List. Report the first
    bad index, reject unrepresentable result sizes and retain nothing.
    O(1+n) time and owned output, O(width) scratch.
    """
    _special_width[width]()
    if len(x) > Int.max // size_of[SignedLogGamma]():
        raise SpecialFunctionError.overflow(0)
    var out_values = List[SignedLogGamma](
        length=len(x), fill=SignedLogGamma(0, 0)
    )
    var src = x.unsafe_ptr()
    var i = 0
    while i <= len(x) - width:
        # SAFETY: i+width <= len(x), scalar alignment.
        var block = src.unsafe_load[width=width](i)
        var (logs, signs) = _signed_group[width](block, i)
        comptime for j in range(width):
            out_values[i + j] = SignedLogGamma(logs[j], Int(signs[j]))
        i += width
    if i < len(x):
        var block = SIMD[.float64, width](x[i])
        for j in range(1, len(x) - i):
            block[j] = x[i + j]
        var (logs, signs) = _signed_group[width](block, i)
        for j in range(len(x) - i):
            out_values[i + j] = SignedLogGamma(logs[j], Int(signs[j]))
    return out_values^


def _correction_delta[
    w: Int
](x: SIMD[.float64, w], d: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # For u=1/x, v=1/(x+d) compute uP(u^2)-vP(v^2) without
    # subtraction of rounded corrections. Horner evaluates P and
    # its divided difference together, including the u==v limit.
    comptime V = SIMD[.float64, w]
    var u = V(1) / x
    var v = V(1) / (x + d)
    var uu = u * u
    var vv = v * v
    var p = V(_stirling_coefficient[10]())
    var diff = V(0)
    comptime for k in range(9, 0, -1):
        diff = diff.fma(vv, p)
        p = p.fma(uu, V(_stirling_coefficient[k]()))
    return (u * (d * v)) * ((v * (u + v)).fma(diff, p))


def _positive_log[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # For well-separated arguments and reflection, shift a
    # positive x < 8 by eight units in a single product.
    comptime V = SIMD[.float64, w]
    var small = x.lt(8)
    if not small.reduce_or():
        return _positive_large[w](x)
    var z = small.select(x, V(1))
    var lo = (z * (z + 1)) * ((z + 2) * (z + 3))
    var hi = ((z + 4) * (z + 5)) * ((z + 6) * (z + 7))
    var adjustment = small.select(log(lo * hi), V(0))
    return _positive_large[w](small.select(z + 8, x)) - adjustment


def _log_difference[
    w: Int
](var x: SIMD[.float64, w], d: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # Positive x <= y. A caller-supplied d can be smaller than an
    # ulp of x. Use recurrence for nearby small arguments. For
    # widely separated small arguments independent logs are safe.
    comptime V = SIMD[.float64, w]
    if (x.ge(4294967296.0) & d.le(8)).reduce_and():
        # Uniformly small d/x. Keep the 1/x correction, including
        # offsets much smaller than one ulp of x.
        return (-d).fma(log(x), (0.5 * d * (V(1) - d)) / x)
    var far = x.lt(8) & d.gt(x * 0.5)
    var direct = V(0)
    if far.reduce_or():
        direct = _positive_log[w](far.select(x, V(1))) - _positive_log[w](
            far.select(y, V(1))
        )
        if far.reduce_and():
            return direct
        x = far.select(V(8), x)
    var raised = V(0)
    var small = x.lt(8)
    if small.reduce_or():
        # raised = product(1+d/(x+j)) - 1. Each factor is <= 1.5.
        var relative = V(0)
        while small.reduce_or():
            var q = small.select(d / x, V(0))
            relative = (relative + 1).fma(q, relative)
            x = small.select(x + 1, x)
            small = x.lt(8)
        raised = log1p(relative)
    var r = d / x
    var l = log1p(r)
    # x*log1p(r) - d = d*(log1p(r)/r - 1). The latter form
    # retains the limit when r is subnormal or rounds down to zero.
    var negligible = r.lt(1e-16)
    var divisor = negligible.select(V(1), r)
    var reduced = negligible.select(V(0), l / divisor - 1)
    var value = (-d).fma(log(x), raised)
    value = (-d).fma(reduced, value)
    value = (V(0.5) - d).fma(l, value)
    return far.select(direct, value + _correction_delta[w](x, d))


def _log_gamma_part(var x: _FloatPair) -> _FloatPair:
    # Here x is at most 2^32 plus a small offset. The constant term
    # cancels from the difference. Keep the first recurrence factor
    # separate so a subnormal input has no subnormal product.
    comptime F = _FloatPair
    var shift = F(0)
    if x.hi < 32:
        var p = F(1)
        for j in range(1, 32):
            p = p * (x + F(Float64(j)))
        shift = x.log() + p.log()
        x = x + F(32)
    var c = _stirling_correction[1](Float64(1) / x.hi)
    return (x - F(0.5)) * (x.log() - F(1)) + F(c) - shift


def _top_ratio[delta: Bool](x: Float64, arg: Float64) -> Float64:
    # A rounded log alone cannot decide overflow. Recompute the
    # difference relative to log(2^1024) with a second word.
    comptime F = _FloatPair
    var a = F(x)
    var difference: F
    if x >= 4294967296.0:
        # Here |d| < 33. Expanding in d/x avoids subtracting two
        # potentially enormous logarithms.
        var d = arg if delta else arg - x
        var inv = 1 / x
        var first = (0.5 * d * (1 - d)) * inv
        var second = (d * (d - 1) * (2 * d - 1) / 12) * inv * inv
        difference = F(-d) * a.log() + F(first + second)
    else:
        var b = a + F(arg) if delta else F(arg)
        difference = _log_gamma_part(a) - _log_gamma_part(b)
    var r = (difference - F(1024) * F.ln_two()).hi
    # |r| < 2e-9, so the omitted terms in exp(r) are below 2e-27.
    return _rescale(1 + r.fma(0.5 * r, r), 1024)


def _ratio[
    delta: Bool, logarithm: Bool, w: Int
](
    x: SIMD[.float64, w], arg: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var b = arg
    comptime if delta:
        b = x + arg
    var valid = isfinite(x) & isfinite(arg) & isfinite(b) & x.gt(0) & b.gt(0)
    var a = valid.select(x, V(1))
    var y = valid.select(b, V(1))
    var offset = y - a
    comptime if delta:
        offset = valid.select(arg, V(0))
    if (valid & offset.eq(0)).reduce_and():
        comptime if logarithm:
            return V(0)
        else:
            return V(1)
    var swap = offset.lt(0)
    var d = abs(offset)
    var lo = swap.select(y, a)
    var hi = swap.select(a, y)
    var value = _log_difference[w](lo, d, hi)
    value = swap.select(-value, value)
    comptime if not logarithm:
        var top = abs(value - 709.782712893384).lt(1e-9)
        value = _wide_exp[w](value)
        if top.reduce_or():
            for i in range(w):
                if top[i]:
                    value[i] = _top_ratio[delta](a[i], arg[i])
        # One-step recurrence can be exact even at the range limits.
        value = offset.eq(1).select(V(1) / a, value)
        value = offset.eq(-1).select(y, value)
    if not (valid & isfinite(value)).reduce_and():
        for j in range(w):
            if not isfinite(x[j]) or not isfinite(arg[j]):
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if x[j] <= 0 or b[j] <= 0:
                raise SpecialFunctionError.domain(base + j)
            if not isfinite(b[j]) or not isfinite(value[j]):
                raise SpecialFunctionError.overflow(base + j)
    return value


def _ratios[
    delta: Bool, logarithm: Bool, w: Int
](
    x: ImmSpan[Float64, _], arg: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    if len(x) != len(arg):
        raise SpecialFunctionError.length_mismatch()
    var result = List[Float64](length=len(x), fill=0)
    var a = x.unsafe_ptr()
    var b = arg.unsafe_ptr()
    var dst = result.unsafe_ptr()
    var i = 0
    while i <= len(x) - w:
        # SAFETY: whole groups in three spans of the same length.
        var l = a.unsafe_load[width=w](i)
        var r = b.unsafe_load[width=w](i)
        dst.unsafe_store[width=w](i, _ratio[delta, logarithm, w](l, r, i))
        i += w
    if i < len(x):
        var l = SIMD[.float64, w](x[i])
        var r = SIMD[.float64, w](arg[i])
        for j in range(1, len(x) - i):
            l[j] = x[i + j]
            r[j] = arg[i + j]
        var v = _ratio[delta, logarithm, w](l, r, i)
        for j in range(len(x) - i):
            result[i + j] = v[j]
    return result^


def gamma_ratio(x: Float64, y: Float64) raises SpecialFunctionError -> Float64:
    """Return Gamma(x)/Gamma(y).

    Require finite inputs and positive finite arguments.
    Reject overflow. Underflow can return zero. Constant work and storage.
    """
    return _ratio[False, False, 1](x, y, 0)


def gamma_ratio_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Pairwise gamma_ratio over unchanged borrowed spans.

    Require equal lengths, then report the first failing index.
    Width is 1, 2, 4 or 8. Empty returns an empty List.
    O(1+n) time and owned output, O(width) extra space.
    """
    return _ratios[False, False, width](x, y)


def log_gamma_ratio(
    x: Float64, y: Float64
) raises SpecialFunctionError -> Float64:
    """Return the logarithm of Gamma(x)/Gamma(y).

    Require finite inputs and positive finite arguments.
    Reject overflow. Constant work and storage.
    """
    return _ratio[False, True, 1](x, y, 0)


def log_gamma_ratio_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Pairwise log_gamma_ratio over unchanged borrowed spans.

    Require equal lengths, then report the first failing index.
    Width is 1, 2, 4 or 8. Empty returns an empty List.
    O(1+n) time and owned output, O(width) extra space.
    """
    return _ratios[False, True, width](x, y)


def gamma_delta_ratio(
    x: Float64, delta: Float64
) raises SpecialFunctionError -> Float64:
    """Return Gamma(x)/Gamma(x+delta).

    Require finite inputs and positive finite x and x+delta.
    Retain the offset even if x+delta rounds to x.
    Reject overflow. Underflow can return zero. Constant work and storage.
    """
    return _ratio[True, False, 1](x, delta, 0)


def gamma_delta_ratio_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], delta: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Pairwise gamma_delta_ratio over unchanged borrowed spans.

    Require equal lengths, then report the first failing index.
    Width is 1, 2, 4 or 8. Empty returns an empty List.
    O(1+n) time and owned output, O(width) extra space.
    """
    return _ratios[True, False, width](x, delta)


def log_gamma_delta_ratio(
    x: Float64, delta: Float64
) raises SpecialFunctionError -> Float64:
    """Return the logarithm of Gamma(x)/Gamma(x+delta).

    Require finite inputs and positive finite x and x+delta.
    Retain the offset even if x+delta rounds to x.
    Reject overflow. Constant work and storage.
    """
    return _ratio[True, True, 1](x, delta, 0)


def log_gamma_delta_ratio_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], delta: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Pairwise log_gamma_delta_ratio over unchanged borrowed spans.

    Require equal lengths, then report the first failing index.
    Width is 1, 2, 4 or 8. Empty returns an empty List.
    O(1+n) time and owned output, O(width) extra space.
    """
    return _ratios[True, True, width](x, delta)
