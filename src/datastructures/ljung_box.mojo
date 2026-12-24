"""Ljung–Box portmanteau test for autocorrelation in a finite series."""

from std.collections import ImmSpan
from std.math import ceil, log
from ._compensated import _Compensated
from ._inference import _check_width
from ._test_tails import _chi_upper
from .sample_statistics import autocorrelation
from .statistics import StatisticsError


@fieldwise_init
struct LjungBoxResult(ImplicitlyCopyable):
    """Owned Q, upper chi-square probability, lag count and adjusted df."""

    var statistic: Float64
    var p_value: Float64
    var lags: Int
    var degrees_of_freedom: Int


def ljung_box[
    width: Int = 1
](
    data: ImmSpan[Float64, _],
    lags: Int = -1,
    fit_dof: Int = 0,
) raises StatisticsError -> LjungBoxResult:
    """Test zero autocorrelation through the specified positive lag.

    Require n >= 2 finite, nonconstant observations. With lags = -1
    choose k = ceil(log(n)), otherwise use k = lags. Require
    0 <= fit_dof < k < n. The reference distribution uses k-fit_dof
    degrees of freedom. Borrow without mutation or retention.
    O(n*k) work and O(n+k+width) scratch for widths 1, 2, 4 and 8.
    """
    _check_width[width]()
    var n = len(data)
    if n < 2:
        raise StatisticsError.insufficient_samples
    var k = Int(ceil(log(Float64(n)))) if lags == -1 else lags
    if k <= 0 or k >= n:
        raise StatisticsError.invalid_lag
    if fit_dof < 0 or fit_dof >= k:
        raise StatisticsError.invalid_fit
    var r = autocorrelation[width](data, k)
    var total = _Compensated()
    for i in range(1, k + 1):
        total.add((r[i] * r[i]) / Float64(n - i))
    var size = Float64(n)
    var q = total.value() * size * (size + 2)
    var df = k - fit_dof
    return LjungBoxResult(q, _chi_upper(q, df), k, df)
