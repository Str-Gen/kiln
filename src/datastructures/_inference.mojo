"""Shared scaled locations and tail conventions for sample tests."""

from std.math import isfinite
from .distributions import _normal_extreme, _normal_small
from .sample_statistics import _Center
from .statistics import StatisticsError


enum Alternative(Equatable, ImplicitlyCopyable, Writable):
    """Choose a two-sided test or a lower or upper directional test.

    For a difference, less and greater refer to the first group minus
    the second. For one sample the comparison is with the assumed mean.
    """

    case two_sided
    case less
    case greater


@fieldwise_init
struct MeanTestResult(ImplicitlyCopyable):
    """Owned signed standard score and p-value for the chosen alternative."""

    var statistic: Float64
    var p_value: Float64


def _check_width[width: Int]():
    comptime assert width in (1, 2, 4, 8), "invalid inference width"


def _known_scale(variance: Float64) raises StatisticsError:
    if not isfinite(variance) or variance <= 0:
        raise StatisticsError.invalid_variance


def _fixed(value: Float64) raises StatisticsError -> _Center:
    if not isfinite(value):
        raise StatisticsError.nonfinite_input
    return _Center(value, 0, 0)


def _gap(a: _Center, b: _Center, unit: Float64) -> Float64:
    # A mean is anchor + radius*offset. Subtract the anchors first
    # to retain sub-ulp differences near a common large location.
    var d = a.anchor - b.anchor
    var scale = max(a.radius, b.radius)
    if scale == 0:
        if isfinite(d):
            return d / unit
        return ((0.5 * a.anchor - 0.5 * b.anchor) / unit) * 2
    var offsets = a.mean * (a.radius / scale) - b.mean * (b.radius / scale)
    if isfinite(d):
        if scale == unit:
            return d / unit + offsets
        # FMA keeps a cancellation with a representable product
        # in one rounding. Scale first if the product is subnormal.
        if scale < 1e-292 and abs(d) <= 4 * scale:
            return (d / scale + offsets) * (scale / unit)
        var gap = offsets.fma(scale, d)
        if isfinite(gap):
            return gap / unit
    # Halve before subtracting opposite signs, restoring the factor
    # only after the division. The true statistic can be infinite.
    var half = 0.5 * a.anchor - 0.5 * b.anchor
    var delta = offsets.fma(scale * 0.5, half)
    return (delta / unit) * 2


def _tail_p(
    statistic: Float64, both: Float64, alternative: Alternative
) -> Float64:
    if alternative == Alternative.two_sided:
        return both
    if (statistic < 0) == (alternative == Alternative.less):
        return both * 0.5
    return 1 - both * 0.5


def _normal_p(z: Float64, alternative: Alternative) -> Float64:
    var t = abs(z)
    if alternative == Alternative.two_sided and t >= 37.5 and t < 39:
        # Apply the factor before the last subnormal rounding.
        return _normal_extreme(t, 2)
    return _tail_p(z, 2 * _normal_small(t), alternative)
