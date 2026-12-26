"""Anderson–Darling normality statistic with direct log survival terms."""

from std.collections import ImmSpan
from std.math import erfc, iota, isfinite, log, log1p, sqrt
from ._compensated import _Compensated, _LaneTotals
from .bounds import _gallop_index
from ._inference import _check_width
from .distributions import NormalDistribution, _mills_factor, _standardize
from .sample_statistics import _Center, _center, _finite_ordered, _scaled_sum
from .statistics import StatisticsError


def _terms[
    width: Int
](
    x: SIMD[.float64, width],
    ordinal: SIMD[.int, width],
    n: Int,
    center: _Center,
    sd: Float64,
) -> SIMD[.float64, width]:
    var z = (_standardize(x, center.anchor, center.radius) - center.mean) / sd
    var u = abs(z)
    # Construct both weight numerators as integers. Neither can round to
    # zero through a subtraction of nearly equal floating values.
    var low = ordinal.cast[.float64]() / Float64(n)
    var high = (2 * n - ordinal).cast[.float64]() / Float64(n)
    var left = z.lt(0)
    var weight = left.select(low, high)
    var other = left.select(high, low)
    var ordinary = u.lt(37.5)
    var a = ordinary.select(u, SIMD[.float64, width](0))
    var small = 0.5 * erfc(a * Float64(0.70710678118654752440084436))
    var value = (-weight).fma(log(small), -other * log1p(-small)) - 1
    if ordinary.reduce_and():
        return value
    # Beyond 37.5 the larger tail has a negligible log. Apply the
    # rank weight before the square to avoid overflowing an otherwise
    # representable weighted contribution from a single extreme point.
    var h = ordinary.select(SIMD[.float64, width](38), u)
    var factor = _mills_factor((1 / h) / h)
    var correction = log(h) + Float64(0.91893853320467274178) - log(factor)
    var extreme = (h * (0.5 * weight)).fma(h, weight * correction) - 1
    return ordinary.select(value, extreme)


def _statistic[
    width: Int
](
    data: ImmSpan[Float64, _], center: _Center, sd: Float64
) raises StatisticsError -> Float64:
    var n = len(data)
    var i = 0
    var total = _Compensated()
    var lanes = _LaneTotals[width]()
    var ptr = data.unsafe_ptr()
    # For a run [i,end) the average odd weight numerator is i+end.
    # Combine equal observations before taking logs. When the current
    # vector is uniform, collect one run per lane in the next group.
    while i <= n - width:
        var last = i + max(width - 1, 1)
        if last < n and data[i] == data[last]:
            comptime if width == 1:
                var end = _gallop_index(data, data[i], lambda a, b: a == b, i)
                var term = _terms[1](
                    data[i], SIMD[.int, 1](i + end), n, center, sd
                )
                total.add(Float64(end - i) * term)
                i = end
            else:
                # Inactive lanes have zero count and a finite log at
                # the anchor, even when the real observations are extreme.
                var x = SIMD[.float64, width](center.anchor)
                var weights = SIMD[.int, width](1)
                var counts = SIMD[.float64, width](0)
                for lane in range(width):
                    if i == n:
                        break
                    var end = _gallop_index(
                        data, data[i], lambda a, b: a == b, i
                    )
                    x[lane] = data[i]
                    weights[lane] = i + end
                    counts[lane] = Float64(end - i)
                    i = end
                lanes.add(counts * _terms[width](x, weights, n, center, sd))
        else:
            # SAFETY: all lanes of this group belong to the sorted span.
            var x = ptr.unsafe_load[width=width, alignment=8](i)
            lanes.add(
                _terms[width](x, 2 * iota[.int, width](i) + 1, n, center, sd)
            )
            i += width
    lanes.merge_into(total)
    while i < n:
        total.add(_terms[1](data[i], SIMD[.int, 1](2 * i + 1), n, center, sd))
        i += 1
    var result = total.value()
    if not isfinite(result):
        raise StatisticsError.arithmetic_overflow
    return max(Float64(0), result)


def _ordered_statistic[
    width: Int
](
    data: ImmSpan[Float64, _], center: _Center, sd: Float64
) raises StatisticsError -> Float64:
    if _finite_ordered[width](data):
        return _statistic[width](data, center, sd)
    var ordered = List[Float64](capacity=len(data))
    for value in data:
        ordered.append(value)
    sort[stable=True](ordered)
    return _statistic[width](ordered, center, sd)


def anderson_darling_normal[
    width: Int = 1
](
    data: ImmSpan[Float64, _], normal: NormalDistribution
) raises StatisticsError -> Float64:
    """Return A² against a fixed normal law. Require n >= 1 finite values.

    Borrow without mutation or retention. Sorted data need O(n) time
    and O(width) scratch, otherwise O(n log n) time and O(n) scratch.
    Width is 1, 2, 4 or 8. Reject a nonfinite result.
    """
    _check_width[width]()
    if not len(data):
        raise StatisticsError.insufficient_samples
    return _ordered_statistic[width](
        data, _Center(normal._mean, normal._scale, 0), 1
    )


def anderson_darling_normal[
    width: Int = 1
](data: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Return unadjusted A² fitted with sample mean and sample SD.

    Require n >= 2 finite, nonconstant observations. Borrow without
    mutation or retention. Sorted data need O(n) time and O(width)
    scratch, otherwise O(n log n) time and O(n) scratch. Width is
    1, 2, 4 or 8. No significance level or p-value is assumed.
    """
    _check_width[width]()
    if len(data) < 2:
        raise StatisticsError.insufficient_samples
    var center = _center[width](data)
    var squares = _scaled_sum[width, True](
        data, center.anchor, center.radius, center.mean
    )
    return _ordered_statistic[width](
        data, center, sqrt(squares / Float64(len(data) - 1))
    )
