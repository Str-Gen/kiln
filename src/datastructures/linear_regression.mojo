"""Ordinary least squares with an intercept and a coefficient of determination."""

from std.collections import ImmSpan
from std.math import frexp, isfinite, sqrt
from ._binary_scale import _rescale
from ._compensated import _Compensated, _LaneTotals
from ._exact_products import _Bins, _Factor, _add_product
from ._inference import _check_width
from ._root_dyadic import _Dyadic
from .sample_statistics import _Center, _center
from .statistics import StatisticsError


@fieldwise_init
struct LinearFit(ImplicitlyCopyable):
    """Owned intercept, slope and fraction of response variation explained."""

    var intercept: Float64
    var slope: Float64
    var r_squared: Float64

    def predict(self, x: Float64) raises StatisticsError -> Float64:
        """Evaluate the rounded line in O(1). Reject nonfinite input or result.
        """
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        var value = self.slope.fma(x, self.intercept)
        if not isfinite(value):
            raise StatisticsError.arithmetic_overflow
        return value


def _moments[
    width: Int
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], cx: _Center, cy: _Center
) -> Tuple[Float64, Float64, Float64]:
    var xx = _Compensated()
    var yy = _Compensated()
    var xy = _Compensated()
    var i = 0
    comptime if width > 1:
        var xs = x.unsafe_ptr()
        var ys = y.unsafe_ptr()
        var xx_lanes = _LaneTotals[width]()
        var yy_lanes = _LaneTotals[width]()
        var xy_lanes = _LaneTotals[width]()
        while i <= len(x) - width:
            # SAFETY: equal lengths and a complete live block in both spans.
            var a = (
                xs.unsafe_load[width=width, alignment=8](i) - cx.anchor
            ) / cx.radius - cx.mean
            var b = (
                ys.unsafe_load[width=width, alignment=8](i) - cy.anchor
            ) / cy.radius - cy.mean
            xx_lanes.add(a * a)
            yy_lanes.add(b * b)
            xy_lanes.add(a * b)
            i += width
        xx_lanes.merge_into(xx)
        yy_lanes.merge_into(yy)
        xy_lanes.merge_into(xy)
    while i < len(x):
        var a = cx.deviation(x[i])
        var b = cy.deviation(y[i])
        xx.add(a * a)
        yy.add(b * b)
        xy.add(a * b)
        i += 1
    return xx.value(), yy.value(), xy.value()


def _quotient(a: _Dyadic, b: _Dyadic) -> Float64:
    # The denominator is strictly positive. Both leading pairs scale
    # to magnitudes below 2**64, even for subnormal observations.
    if not a.sign:
        return 0
    var p = a.base + len(a.words) - 1
    var q = b.base + len(b.words) - 1
    return _rescale(a.scaled(p) / b.scaled(q), 64 * (p - q))


def _refine_fit(
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises StatisticsError -> LinearFit:
    # Accumulate raw moments exactly. Form each determinant before
    # converting its leading words to binary64. No rounded slope feeds
    # back into a nearly cancelled intercept.
    var sx = _Bins(fill=0)
    var sy = _Bins(fill=0)
    var xx = _Bins(fill=0)
    var yy = _Bins(fill=0)
    var xy = _Bins(fill=0)
    var one = _Factor(1)
    for i in range(len(x)):
        var a = _Factor(x[i])
        var b = _Factor(y[i])
        _add_product(sx, a, one, 1)
        _add_product(sy, b, one, 1)
        _add_product(xx, a, a, 1)
        _add_product(yy, b, b, 1)
        _add_product(xy, a, b, 1)
    var n = len(x)
    var lo = n & 0xFFFFFFFF
    var count = _Dyadic(Float64(n - lo)).plus(_Dyadic(Float64(lo)))
    var u = _Dyadic.from_products(sx)
    var v = _Dyadic.from_products(sy)
    var a = _Dyadic.from_products(xx)
    var b = _Dyadic.from_products(yy)
    var cross = _Dyadic.from_products(xy)
    var dx = count.product(a).plus(u.product(u), -1)
    var dy = count.product(b).plus(v.product(v), -1)
    var cov = count.product(cross).plus(u.product(v), -1)
    var offset = v.product(a).plus(u.product(cross), -1)
    var slope = _quotient(cov, dx)
    var intercept = _quotient(offset, dx)
    if not (isfinite(slope) and isfinite(intercept)):
        raise StatisticsError.arithmetic_overflow
    var score = _quotient(cov.product(cov), dx.product(dy))
    return LinearFit(intercept, slope, min(Float64(1), score))


def linear_regression[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises StatisticsError -> LinearFit:
    """Fit y = intercept + slope*x, using O(n) time and bounded scratch.

    Borrow equal-length finite samples with at least two observations
    and a nonconstant predictor. A constant response has score one.
    Allow aliasing. Reject coefficients outside finite binary64 range.
    Width is 1, 2, 4 or 8. The result retains no observations.
    """
    _check_width[width]()
    if len(x) != len(y):
        raise StatisticsError.length_mismatch
    if len(x) < 2:
        raise StatisticsError.insufficient_samples
    var cx = _center[width](x)
    var cy = _center[width, True](y)
    if cy.radius == 0:
        return LinearFit(cy.anchor, 0, 1)
    var (xx, yy, xy) = _moments[width](x, y, cx, cy)
    var q = xy / xx
    var rx = frexp(cx.radius)
    var ry = frexp(cy.radius)
    var slope = _rescale(q * ry[0] / rx[0], Int(ry[1]) - Int(rx[1]))
    var base = (-slope).fma(cx.anchor, cy.anchor)
    var intercept = (-q).fma(cx.mean, cy.mean).fma(cy.radius, base)
    # Refine after losing about ten bits to cancellation. Subnormal
    # slopes can also lose significant bits before multiplication.
    if (
        not isfinite(intercept)
        or not isfinite(slope)
        or abs(slope) < Float64(2.2250738585072014e-308)
        or abs(xy) * 1024 < sqrt(xx * yy)
        or abs(intercept) * 1024 < max(abs(cy.anchor), cy.radius)
    ):
        return _refine_fit(x, y)
    return LinearFit(intercept, slope, min(Float64(1), q * (xy / yy)))
