"""Stable logistic transforms and natural-logarithm addition."""

from std.collections import ImmSpan
from std.math import exp, inf, isfinite, isnan, log, log1p
from ._compensated import _Compensated, _LaneTotals
from ._probability import _load_tail
from ._special import (
    SpecialFunctionError,
    _special_width,
    _special_values,
    _wide_exp,
)


def _check_nan[
    w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError:
    if isnan(x).reduce_or():
        for i in range(w):
            if isnan(x[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)


def _sigmoid[
    w: Int, slope: Bool
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    _check_nan[w](x, base)
    var z = _wide_exp[w](-abs(x))
    var den = 1 + z
    comptime if slope:
        return z / (den * den)
    else:
        return x.lt(0).select(z, SIMD[.float64, w](1)) / den


def logistic_sigmoid(x: Float64) raises SpecialFunctionError -> Float64:
    """Map a log odds value to a probability. Accept both infinities."""
    return _sigmoid[1, False](x, 0)


def logistic_sigmoid_prime(x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the even derivative directly, including saturated tails."""
    return _sigmoid[1, True](x, 0)


def logistic_sigmoid_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Return one sigmoid per input. Reject the first NaN by zero-based index.
    """
    return _special_values[width](values, _sigmoid[width, False])


def logistic_sigmoid_prime_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Return one slope per input in order. Accept both infinities."""
    return _special_values[width](values, _sigmoid[width, True])


def _logit[
    w: Int
](p: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    if not (p.ge(0) & p.le(1)).reduce_and():
        for i in range(w):
            if not isfinite(p[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)
            if p[i] < 0 or p[i] > 1:
                raise SpecialFunctionError.domain(base + i)
    # The displacement is exact on [1/4,1], even next to one half.
    var lower = p.lt(0.25)
    var y = log1p((2 * p - 1) / (1 - p))
    if lower.reduce_or():
        var tiny = p.lt(2.2250738585072014e-308)
        var a = log(tiny.select(p * 18014398509481984.0, p / (1 - p)))
        a = tiny.select(a - 37.42994775023705, a)
        y = lower.select(a, y)
    return y


def logit(p: Float64) raises SpecialFunctionError -> Float64:
    """Return natural log odds on [0,1] with infinite endpoint limits."""
    return _logit[1](p, 0)


def logit_many[
    width: Int = 1
](probabilities: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Transform a borrowed probability span. Reject the first invalid index."""
    return _special_values[width](probabilities, _logit[width])


def _logadd[
    w: Int
](
    a: SIMD[.float64, w], b: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    if (isnan(a) | isnan(b)).reduce_or():
        for i in range(w):
            if isnan(a[i]) or isnan(b[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)
    var high = a.gt(b).select(a, b)
    var delta = -abs(a - b)
    var sum = high + log1p(_wide_exp[w](delta))
    return isfinite(high).select(sum, high)


def logaddexp(a: Float64, b: Float64) raises SpecialFunctionError -> Float64:
    """Return log(exp(a)+exp(b)) with negative infinity as identity."""
    return _logadd[1](a, b, 0)


def logaddexp_many[
    width: Int = 1
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Add pairs in log space. Check lengths before the first NaN."""
    _special_width[width]()
    if len(a) != len(b):
        raise SpecialFunctionError.length_mismatch()

    def apply(
        x: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {b} -> SIMD[.float64, width]:
        return _logadd[width](x, _load_tail[width](b, i), i)

    return _special_values[width](a, apply)


def _maximum[
    w: Int
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> Float64:
    var best = SIMD[.float64, w](-inf[.float64]())
    var i = 0
    while i <= len(values) - w:
        # SAFETY: i+w <= len(values) on each iteration.
        var x = values.unsafe_ptr().unsafe_load[width=w](i)
        _check_nan[w](x, i)
        best = x.gt(best).select(x, best)
        i += w
    var high = best.reduce_max()
    while i < len(values):
        _check_nan[1](values[i], i)
        high = max(high, values[i])
        i += 1
    return high


@inline(.always)
def _shifted[
    w: Int
](x: SIMD[.float64, w], peak: Float64, mut removed: Bool) -> SIMD[.float64, w]:
    var d = x - peak
    # Accumulate in units of 2**-512. In the far tail, split the
    # exponent before multiplying, so many tiny terms can survive.
    var ordinary = d.ge(-700)
    var u = exp(ordinary.select(d, d * 0.5))
    var terms = u * 1.3407807929942597e154
    terms = ordinary.select(terms, terms * u)
    if not removed and x.eq(peak).reduce_or():
        for lane in range(w):
            if x[lane] == peak:
                terms[lane] = 0
                removed = True
                break
    return terms


def logsumexp[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> Float64:
    """Return the natural log of a sum of exponentials in two passes.

    Negative infinity is the identity and positive infinity absorbs finite
    terms. Return negative infinity for an empty span. Reject any NaN.
    Use O(n) time and O(width) scratch with 1, 2, 4 or 8 lanes.
    """
    _special_width[width]()
    var high = _maximum[width](values)
    if not isfinite(high) or len(values) == 1:
        return high
    var end = len(values) - len(values) % width
    var removed = False
    var lanes = _LaneTotals[width]()
    for i in range(0, end, width):
        # SAFETY: only complete blocks within the immutable span.
        var x = values.unsafe_ptr().unsafe_load[width=width](i)
        lanes.add(_shifted[width](x, high, removed))
    var total = _Compensated()
    lanes.merge_into(total)
    for i in range(end, len(values)):
        total.add(_shifted[1](values[i], high, removed))
    return high + log1p(total.value() * 7.458340731200207e-155)
