"""One- and two-sample mean tests for known population variances."""

from std.collections import Array, ImmSpan
from std.math import hypot, ldexp, sqrt
from ._exact_products import _Bins, _Factor, _add_product, _scaled_products
from ._inference import (
    Alternative,
    MeanTestResult,
    _check_width,
    _fixed,
    _gap,
    _known_scale,
    _normal_p,
)
from .sample_statistics import _center
from .statistics import StatisticsError


def _weighted_sum(
    mut bins: _Bins, values: ImmSpan[Float64, _], count: Int, direction: Int
):
    # A span length can exceed the exact integer range of binary64.
    # Split such weights into two exactly representable factors.
    var lo = _Factor(Float64(count & 0xFFFFFFFF))
    var hi = _Factor(Float64(count - (count & 0xFFFFFFFF)))
    for x in values:
        var value = _Factor(x)
        _add_product(bins, value, lo, direction)
        if count > 0xFFFFFFFF:
            _add_product(bins, value, hi, direction)


def _exact_z(
    left: ImmSpan[Float64, _], right: ImmSpan[Float64, _], se: Float64
) -> Float64:
    # The numerator m*sum(left)-n*sum(right) is exact in the shared
    # product bins. Each span holds fewer than 2^60 Float64 elements.
    var bins = _Bins(fill=0)
    _weighted_sum(bins, left, len(right), 1)
    _weighted_sum(bins, right, len(left), -1)
    var (head, power) = _scaled_products(bins)
    if head == 0:
        return 0
    var z = head / (Float64(len(left)) * Float64(len(right))) / se
    # For nonzero sums, power lies in [-1128,1140]. Split it so
    # both powers of two are normal, preserving subnormal results.
    var first = power // 2
    return ldexp(ldexp(z, Int32(first)), Int32(power - first))


def _se(variance: Float64, n: Int) raises StatisticsError -> Float64:
    _known_scale(variance)
    # A finite positive variance can underflow when divided by n.
    return sqrt(variance) / sqrt(Float64(n))


def one_sample_z_test(
    mean: Float64,
    variance: Float64,
    count: Int,
    assumed_mean: Float64 = 0,
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> MeanTestResult:
    """Compare a finite sample mean to a finite null in constant work and space.

    Require a positive count and positive finite population variance.
    Return an independent result. A constant sample is allowed.
    """
    if count < 1:
        raise StatisticsError.insufficient_samples
    var z = _gap(_fixed(mean), _fixed(assumed_mean), _se(variance, count))
    return MeanTestResult(z, _normal_p(z, alternative))


def one_sample_z_test[
    width: Int = 1
](
    data: ImmSpan[Float64, _],
    variance: Float64,
    assumed_mean: Float64 = 0,
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> MeanTestResult:
    """Test a sample mean with a positive finite known population variance.

    Borrow a nonempty finite sample and require a finite null mean.
    O(n) work and O(width) scratch for widths 1, 2, 4 or 8. No mutation
    or retained borrows. Singleton and constant inputs are valid.
    """
    _check_width[width]()
    if not len(data):
        raise StatisticsError.insufficient_samples
    var se = _se(variance, len(data))
    var x = _center[width, True](data)
    var null = _fixed(assumed_mean)
    var z: Float64
    if x.radius > 1024 * se:
        # A tiny known standard error can magnify a lost offset.
        var value: Array[Float64, 1] = [assumed_mean]
        z = _exact_z(data, ImmSpan(value), se)
    else:
        z = _gap(x, null, se)
    return MeanTestResult(z, _normal_p(z, alternative))


def two_sample_z_test[
    width: Int = 1
](
    left: ImmSpan[Float64, _],
    right: ImmSpan[Float64, _],
    left_variance: Float64,
    right_variance: Float64,
    alternative: Alternative = Alternative.two_sided,
) raises StatisticsError -> MeanTestResult:
    """Test equality of independent means using known population variances.

    Return the standardized left-minus-right difference and p-value.
    Require positive finite variances and nonempty finite samples.
    Borrow without mutation or retention. O(n+m) work and O(width)
    scratch for widths 1, 2, 4 or 8.
    """
    _check_width[width]()
    if not len(left) or not len(right):
        raise StatisticsError.insufficient_samples
    var a = _se(left_variance, len(left))
    var b = _se(right_variance, len(right))
    var x = _center[width, True](left)
    var y = _center[width, True](right)
    var se = hypot(a, b)
    var z: Float64
    if max(x.radius, y.radius) > 1024 * se:
        z = _exact_z(left, right, se)
    else:
        z = _gap(x, y, se)
    return MeanTestResult(z, _normal_p(z, alternative))
