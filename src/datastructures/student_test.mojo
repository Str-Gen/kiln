"""One-sample, independent and matched Student mean tests."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from ._inference import (
    Alternative,
    _check_width,
    _fixed,
    _gap,
    _known_scale,
    _tail_p,
)
from ._test_tails import _student_both
from .sample_statistics import _Center, _center, _scaled_sum
from .statistics import StatisticsError


@fieldwise_init
struct StudentResult(ImplicitlyCopyable):
    """Owned signed t statistic, p-value and positive (possibly fractional) df.
    """

    var statistic: Float64
    var p_value: Float64
    var degrees_of_freedom: Float64


trait SampleVarianceRule:
    """Choose the scale and reference degrees of freedom for two means.

    Inputs are the unbiased variances in a common rescaled unit, then
    the two counts (both at least two). At least one variance is positive.
    Return a positive finite standard error in that same unit and finite
    df >= 1. The error must scale linearly if both sample units change,
    while df must stay fixed. No mutation. Built-ins take O(1) work and
    space. A custom rule adds its own cost.
    """

    def estimate(
        self, left: Float64, right: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        ...


struct WelchVariance(SampleVarianceRule):
    """Use distinct variances and Welch–Satterthwaite degrees of freedom."""

    def __init__(out self):
        pass

    def estimate(
        self, left: Float64, right: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        """Combine two independent estimates under the SampleVarianceRule contract.
        """
        var a = left / Float64(n)
        var b = right / Float64(m)
        var total = a + b
        var x = a / total
        var y = b / total
        var df = 1 / (x * x / Float64(n - 1) + y * y / Float64(m - 1))
        return sqrt(total), max(Float64(1), df)


struct PooledVariance(SampleVarianceRule):
    """Assume a common population variance and pool residual sums of squares."""

    def __init__(out self):
        pass

    def estimate(
        self, left: Float64, right: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        """Combine two independent estimates under the SampleVarianceRule contract.
        """
        var df = Float64(n - 1) + Float64(m - 1)
        var pooled = (Float64(n - 1) * left + Float64(m - 1) * right) / df
        return sqrt(pooled * (1 / Float64(n) + 1 / Float64(m))), df


struct AdaptiveVariance(SampleVarianceRule):
    """Use Welch if one sample SD exceeds twice the other, else pool."""

    def __init__(out self):
        pass

    def estimate(
        self, left: Float64, right: Float64, n: Int, m: Int
    ) -> Tuple[Float64, Float64]:
        """Apply the pinned Boost.Math rule under the SampleVarianceRule contract.
        """
        if left > 4 * right or right > 4 * left:
            return WelchVariance().estimate(left, right, n, m)
        return PooledVariance().estimate(left, right, n, m)


def _student_result(
    t: Float64, df: Float64, alternative: Alternative
) raises StatisticsError -> StudentResult:
    var both = _student_both(abs(t), df)
    return StudentResult(t, _tail_p(t, both, alternative), df)


def _variance[
    width: Int
](data: ImmSpan[Float64, _], center: _Center, scale: Float64) -> Float64:
    if center.radius == 0:
        return 0
    var ss = _scaled_sum[width, True](
        data, center.anchor, center.radius, center.mean
    )
    var factor = center.radius / scale
    return (ss / Float64(len(data) - 1)) * factor * factor


def one_sample_t_test(
    mean: Float64,
    sample_variance: Float64,
    count: Int,
    assumed_mean: Float64 = 0,
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> StudentResult:
    """Test a finite mean against a finite null from a summary.

    Require count >= 2 and a finite positive unbiased sample variance.
    O(1) storage and bounded tail evaluation. Return a fresh value.
    """
    if count < 2:
        raise StatisticsError.insufficient_samples
    _known_scale(sample_variance)
    var t = _gap(
        _fixed(mean),
        _fixed(assumed_mean),
        sqrt(sample_variance) / sqrt(Float64(count)),
    )
    return _student_result(t, Float64(count - 1), alternative)


def one_sample_t_test[
    width: Int = 1
](
    data: ImmSpan[Float64, _],
    assumed_mean: Float64 = 0,
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> StudentResult:
    """Test a sample mean against a finite assumed mean.

    Borrow at least two finite observations with positive spread.
    Never mutate or retain them. O(n) work and O(width) scratch for
    widths 1, 2, 4 or 8 plus a bounded tail evaluation.
    """
    _check_width[width]()
    if len(data) < 2:
        raise StatisticsError.insufficient_samples
    var null = _fixed(assumed_mean)
    var center = _center[width](data)
    var s2 = _variance[width](data, center, center.radius)
    var t = _gap(center, null, center.radius) / sqrt(s2 / Float64(len(data)))
    return _student_result(t, Float64(len(data) - 1), alternative)


def two_sample_t_test[
    width: Int = 1
](
    left: ImmSpan[Float64, _],
    right: ImmSpan[Float64, _],
    rule: Some[SampleVarianceRule] = WelchVariance(),
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> StudentResult:
    """Test equality of independent means, with left minus right as contrast.

    Borrow two finite spans with at least two elements each. One may
    be constant. Reject two constant samples or an invalid rule result.
    No mutation or retained references. O(n+m) work and O(width)
    scratch plus the rule and bounded tail. Widths 1, 2, 4 or 8.
    """
    _check_width[width]()
    if len(left) < 2 or len(right) < 2:
        raise StatisticsError.insufficient_samples
    var a = _center[width, True](left)
    var b = _center[width, True](right)
    var scale = max(a.radius, b.radius)
    if scale == 0:
        raise StatisticsError.constant_sample
    var l = _variance[width](left, a, scale)
    var r = _variance[width](right, b, scale)
    var (se, df) = rule.estimate(l, r, len(left), len(right))
    if not isfinite(se) or se <= 0 or not isfinite(df) or df < 1:
        raise StatisticsError.invalid_rule
    return _student_result(_gap(a, b, scale) / se, df, alternative)


def paired_t_test[
    width: Int = 1
](
    left: ImmSpan[Float64, _],
    right: ImmSpan[Float64, _],
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> StudentResult:
    """Test for zero mean of matched left-minus-right differences.

    Borrow equal-length finite samples with at least two pairs and
    nonconstant differences. Inputs can alias and remain unchanged.
    Use O(n) work and scratch plus the bounded tail, widths 1, 2, 4 or 8.
    """
    _check_width[width]()
    var n = len(left)
    if n != len(right):
        raise StatisticsError.length_mismatch
    if n < 2:
        raise StatisticsError.insufficient_samples
    var diff = List[Float64](length=n, fill=0)
    var i = 0
    var scale = False
    comptime if width > 1:
        var a = left.unsafe_ptr()
        var b = right.unsafe_ptr()
        var outptr = diff.unsafe_ptr()
        while i <= n - width:
            # SAFETY: all three spans have n initialized Float64 values.
            var x = a.unsafe_load[width=width, alignment=8](i)
            var y = b.unsafe_load[width=width, alignment=8](i)
            var d = x - y
            scale = scale or not isfinite(d).reduce_and()
            outptr.unsafe_store[width=width, alignment=8](i, d)
            i += width
    while i < n:
        diff[i] = left[i] - right[i]
        scale = scale or not isfinite(diff[i])
        i += 1
    if scale:
        # A common factor cancels from the t ratio. Halve first
        # only for this exceptional range, then validate as usual.
        for j in range(n):
            diff[j] = 0.5 * left[j] - 0.5 * right[j]
    return one_sample_t_test[width](diff, 0, alternative)
