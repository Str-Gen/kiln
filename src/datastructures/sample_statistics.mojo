"""Finite sample summaries. See docs/sample-statistics.md."""

from std.bit import count_leading_zeros
from std.collections import Array, ImmSpan
from std.math import isfinite, sqrt
from std.memory import bitcast
from ._compensated import _Compensated, _LaneTotals
from .selection import nth_element
from .integer_sort import integer_sort
from .statistics import StatisticsError


def _positive_zero(x: Float64) -> Float64:
    return Float64(0) if x == 0 else x


def _midpoint(x: Float64, y: Float64) -> Float64:
    # Halving a rounded sum is exact except near underflow, where the
    # original sum is exact. Overflow requires two large, normal operands.
    var total = x + y
    if not isfinite(total):
        return x * 0.5 + y * 0.5
    return _positive_zero(total * 0.5)


def _gap_error(high: Float64, low: Float64, gap: Float64) -> Float64:
    # FastTwoSum on high and -low in decreasing order of magnitude.
    # Require a finite rounded difference and nearest-even arithmetic.
    if abs(high) >= abs(low):
        return -low - (gap - high)
    return high - (gap + low)


def _closer(x: Float64, y: Float64, lo: Float64, hi: Float64) -> Bool:
    # Every observation is at or below lo, or at or above hi. Distances
    # share the offset (hi-lo)/2, which need never be rounded here.
    if x <= lo:
        if y <= lo:
            return x > y
        var left = lo - x
        var right = y - hi
        if left != right:
            return left < right
        return _gap_error(lo, x, left) < _gap_error(y, hi, right)
    if y > lo:
        return x < y
    var right = x - hi
    var left = lo - y
    if right != left:
        return right < left
    return _gap_error(x, hi, right) < _gap_error(lo, y, left)


def _add_term(mut bins: Array[Int, 66], value: Float64):
    # Signed base 2^32 digits in units of 2^-1074. Up to four terms
    # before carrying. A 53-bit significand touches at most three bins.
    var bits = bitcast[.uint64](value)
    var exponent = Int((bits >> 52) & 2047)
    var mantissa = bits & UInt64(0x000FFFFFFFFFFFFF)
    if exponent:
        mantissa |= UInt64(1) << 52
    var shift = max(0, exponent - 1)
    var index = shift // 32
    var offset = UInt64(shift % 32)
    var sign = -1 if bits >> 63 else 1
    var partial = mantissa << offset
    bins[index] += sign * Int(UInt32(partial))
    bins[index + 1] += sign * Int(partial >> 32)
    if offset:
        bins[index + 2] += sign * Int(mantissa >> (64 - offset))


def _exact_gaps(a: Float64, b: Float64, c: Float64, d: Float64) -> Float64:
    # Round ((a-b)+(c-d))/2 once. Both gaps are nonnegative and their
    # mean is bounded by the largest finite observation magnitude.
    var bins = Array[Int, 66](fill=0)
    _add_term(bins, a)
    _add_term(bins, -b)
    _add_term(bins, c)
    _add_term(bins, -d)
    for i in range(65):
        bins[i + 1] += bins[i] >> 32
        bins[i] &= 0xFFFFFFFF
    var top = 65
    while top > 0 and not bins[top]:
        top -= 1
    if not bins[top]:
        return 0
    var last = 32 * top + 63 - Int(count_leading_zeros(UInt64(bins[top])))
    # At least the low bit is discarded for division by two. Keep
    # at most 53 bits, then round the remainder with ties to even.
    var shift = max(1, last - 52)
    var q = UInt64(0)
    for i in reversed(range(shift, last + 1)):
        q = (q << 1) | UInt64((bins[i // 32] >> (i % 32)) & 1)
    var word = (shift - 1) // 32
    var mask = 1 << ((shift - 1) % 32)
    if bins[word] & mask:
        var sticky = bins[word] & (mask - 1)
        for i in range(word):
            sticky |= bins[i]
        if sticky or (q & 1):
            q += 1
    return bitcast[.float64](q + (UInt64(shift - 1) << 52))


def _mean_gaps(a: Float64, b: Float64, c: Float64, d: Float64) -> Float64:
    var x = a - b
    var y = c - d
    if (
        isfinite(x)
        and isfinite(y)
        and _gap_error(a, b, x) == 0
        and _gap_error(c, d, y) == 0
    ):
        return _midpoint(x, y)
    return _exact_gaps(a, b, c, d)


def _middle(
    mut buffer: List[Float64],
    less: Some[def(Float64, Float64) -> Bool],
) raises StatisticsError -> Tuple[Float64, Float64]:
    var n = len(buffer)
    var mid = n // 2
    try:
        nth_element(Span(buffer), mid, less)
    except:
        # Internal precondition: callers have rejected empty samples.
        raise StatisticsError.invalid_state
    var upper = buffer[mid]
    if n % 2:
        return upper, upper
    var lower = buffer[0]
    for i in range(1, mid):
        if less(lower, buffer[i]):
            lower = buffer[i]
    return lower, upper


def _copy(data: ImmSpan[Float64, _]) raises StatisticsError -> List[Float64]:
    if not data:
        raise StatisticsError.insufficient_samples
    var buffer = List[Float64](capacity=len(data))
    for value in data:
        if not isfinite(value):
            raise StatisticsError.nonfinite_input
        buffer.append(value)
    return buffer^


def _less(a: Float64, b: Float64) -> Bool:
    return a < b


def sample_median(data: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Select the middle value or nearest-even mean of the central pair.

    Require nonempty finite input and nearest-even binary64 with gradual
    underflow. Return positive zero for a zero result. Borrow without
    mutation or retention. O(n) worst-case work and one n-element copy,
    plus O(log(n+1)) stack. No partial result on failure.
    """
    var buffer = _copy(data)
    var (lo, hi) = _middle(buffer, _less)
    return _midpoint(lo, hi)


def sample_median_mad(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> Tuple[Float64, Float64]:
    """Return the sample median and unscaled median absolute deviation.

    Take deviations from the exact center before rounding either result.
    Both use the arithmetic mean of the two central values for even n.
    Same finite, nonempty input, rounding, failures, ownership and O(n)
    bounds as sample_median. Reuse its single scratch copy.
    """
    var buffer = _copy(data)
    var (lo, hi) = _middle(buffer, _less)
    var median = _midpoint(lo, hi)

    def nearer(x: Float64, y: Float64) {lo, hi} -> Bool:
        return _closer(x, y, lo, hi)

    var (x, y) = _middle(buffer, nearer)
    if len(buffer) % 2:
        return median, abs(x - lo)
    if x <= lo and y <= lo:
        return median, _mean_gaps(lo, x, hi, y)
    if x >= hi and y >= hi:
        return median, _mean_gaps(x, lo, y, hi)
    return median, _midpoint(max(x, y), -min(x, y))


def median_absolute_deviation(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return only the unscaled MAD from sample_median_mad.

    Same preconditions and errors. O(n) time and space. Never mutate or
    retain the input. A singleton or constant sample gives positive zero.
    """
    return sample_median_mad(data)[1]


@fieldwise_init
struct _Center(ImplicitlyCopyable):
    var anchor: Float64
    var radius: Float64
    var mean: Float64

    def deviation(self, x: Float64) -> Float64:
        return (x - self.anchor) / self.radius - self.mean


def _scaled_sum[
    width: Int, square: Bool
](
    data: ImmSpan[Float64, _], anchor: Float64, radius: Float64, mean: Float64
) -> Float64:
    # Positive radius. Sum normalized offsets, or their centered squares.
    var total = _Compensated()
    var i = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        var lanes = _LaneTotals[width]()
        while i <= len(data) - width:
            # SAFETY: a full group is present, with Float64 alignment.
            var x = ptr.unsafe_load[width=width, alignment=8](i)
            var v = (x - anchor) / radius
            comptime if square:
                v -= mean
                v *= v
            lanes.add(v)
            i += width
        lanes.merge_into(total)
    while i < len(data):
        var v = (data[i] - anchor) / radius
        comptime if square:
            v -= mean
            v *= v
        total.add(v)
        i += 1
    return total.value()


def _center[
    width: Int = 1, allow_constant: Bool = False
](data: ImmSpan[Float64, _]) raises StatisticsError -> _Center:
    if not len(data):
        raise StatisticsError.insufficient_samples
    var low = data[0]
    var high = data[0]
    var i = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        var lo = SIMD[.float64, width](low)
        var hi = lo
        while i <= len(data) - width:
            # SAFETY: only complete groups within the borrowed span.
            var v = ptr.unsafe_load[width=width, alignment=8](i)
            if not isfinite(v).reduce_and():
                raise StatisticsError.nonfinite_input
            lo = v.lt(lo).select(v, lo)
            hi = v.gt(hi).select(v, hi)
            i += width
        low = lo.reduce_min()
        high = hi.reduce_max()
    while i < len(data):
        var x = data[i]
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        low = min(low, x)
        high = max(high, x)
        i += 1
    if low == high:
        comptime if allow_constant:
            # Only consumers that handle zero radius before dividing.
            return _Center(low, 0, 0)
        else:
            raise StatisticsError.constant_sample
    # Subtract before dividing so a large offset doesn't erase the
    # variation. Do not form a potentially infinite inverse radius.
    var anchor = _midpoint(low, high)
    var radius = max(high - anchor, anchor - low)
    var total = _scaled_sum[width, False](data, anchor, radius, 0)
    return _Center(anchor, radius, total / Float64(len(data)))


def population_shape(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> Tuple[Float64, Float64]:
    """Return population skewness and excess kurtosis, without bias correction.

    For central moments m_j averaged over all n observations, return
    m3 / m2**1.5 and m4 / m2**2 - 3. Reject empty, nonfinite and
    constant samples, including singletons. Read without mutation or
    retention. O(n+1) time and O(1) scratch. Use centered, scaled
    Float64 arithmetic and compensated sums with gradual underflow.
    """
    var center = _center(data)
    var second = _Compensated()
    var third = _Compensated()
    var fourth = _Compensated()
    for x in data:
        var d = center.deviation(x)
        var q = d * d
        second.add(q)
        third.add(q * d)
        fourth.add(q * q)
    var s = second.value()
    var variance = s / Float64(len(data))
    return (third.value() / s) / sqrt(variance), (
        fourth.value() / s
    ) / variance - 3


def population_skewness(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return the skewness from population_shape in O(n+1) time, O(1) space.

    Borrow without mutation. Reject empty, nonfinite and constant samples.
    """
    return population_shape(data)[0]


def population_excess_kurtosis(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return the excess from population_shape in O(n+1) time, O(1) space.

    Borrow without mutation. Reject empty, nonfinite and constant samples.
    """
    return population_shape(data)[1]


def _correlation_limit(value: Float64) -> Float64:
    # Cauchy-Schwarz bounds the exact result. Trim final roundoff.
    return max(Float64(-1), min(Float64(1), value))


def _lag_product[width: Int](data: ImmSpan[Float64, _], lag: Int) -> Float64:
    var stop = len(data) - lag
    var acc = _Compensated()
    var start = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        while stop - start >= width:
            # At most 32 products per lane between compensated updates.
            var end = start + min(32, (stop - start) // width) * width
            var chunk = SIMD[.float64, width](0)
            for i in range(start, end, width):
                # SAFETY: i+width+lag <= end+lag <= len(data). Both
                # loads require only the scalar alignment of the span.
                var a = ptr.unsafe_load[width=width](i)
                var b = ptr.unsafe_load[width=width](i + lag)
                chunk += a * b
            acc.add(chunk.reduce_add())
            start = end
    for i in range(start, stop):
        acc.add(data[i] * data[i + lag])
    return acc.value()


def autocorrelation[
    width: Int = 1
](data: ImmSpan[Float64, _], max_lag: Int) raises StatisticsError -> List[
    Float64
]:
    """Return lags 0 through max_lag with one full-sample denominator.

    Sum centered products at gap h for all n-h pairs, divided by
    the sum of all n squared deviations, with no small-sample adjustment.
    Reject empty data, then lags outside 0…n-1, then nonfinite and
    constant samples. Lag zero is exactly one for valid inputs.
    Borrow without mutation or retention. For k=max_lag, O(n(k+1))
    time, k+1 owned outputs and n scratch floats (none for k=0).
    The default width one uses compensated scalar sums. Larger power-
    of-two widths use O(width) extra lane storage and change rounding.
    """
    comptime assert width > 0 and (width & (width - 1)) == 0
    var n = len(data)
    if n == 0:
        raise StatisticsError.insufficient_samples
    if max_lag < 0 or max_lag >= n:
        raise StatisticsError.invalid_lag
    var center = _center[width](data)
    var result = List[Float64](capacity=max_lag + 1)
    result.append(1)
    if max_lag == 0:
        return result^
    var deviations: List[Float64]
    var denominator: Float64
    comptime if width == 1:
        deviations = List[Float64](capacity=n)
        var squared = _Compensated()
        for x in data:
            var d = center.deviation(x)
            deviations.append(d)
            squared.add(d * d)
        denominator = squared.value()
    else:
        deviations = List[Float64](length=n, fill=0)
        var src = data.unsafe_ptr()
        var dest = deviations.unsafe_ptr()
        var i = 0
        while i <= n - width:
            # SAFETY: n initialized entries on both sides, whole
            # groups only. Neither buffer changes size inside the loop.
            var x = src.unsafe_load[width=width, alignment=8](i)
            var d = (x - center.anchor) / center.radius - center.mean
            dest.unsafe_store[width=width, alignment=8](i, d)
            i += width
        while i < n:
            deviations[i] = center.deviation(data[i])
            i += 1
        denominator = _lag_product[width](deviations, 0)
    for lag in range(1, max_lag + 1):
        var product = _lag_product[width](deviations, lag)
        result.append(_correlation_limit(product / denominator))
    return result^


def _finite_ordered[
    width: Int
](data: ImmSpan[Float64, _]) raises StatisticsError -> Bool:
    # Validate the whole span even after finding an inversion.
    if not len(data):
        return True
    if not isfinite(data[0]):
        raise StatisticsError.nonfinite_input
    var i = 1
    var ordered = True
    comptime if width > 1:
        var p = data.unsafe_ptr()
        while i <= len(data) - width:
            # SAFETY: i >= 1 and both shifted blocks are fully live.
            var a = p.unsafe_load[width=width, alignment=8](i - 1)
            var b = p.unsafe_load[width=width, alignment=8](i)
            if not isfinite(b).reduce_and():
                raise StatisticsError.nonfinite_input
            ordered &= a.le(b).reduce_and()
            i += width
    while i < len(data):
        if not isfinite(data[i]):
            raise StatisticsError.nonfinite_input
        ordered &= data[i - 1] <= data[i]
        i += 1
    return ordered


@inline(.always)
def _float_rank_key(x: Float64) -> UInt64:
    # Inverse of the finite key mapping used to bracket exact roots.
    # Both zeros share a position, so stability resolves their tie.
    var sign = UInt64(1) << 63
    var word = bitcast[.uint64](x)
    return sign - (word ^ sign) if word >= sign else sign + word


def _rank_order(data: ImmSpan[Float64, _], ordered: Bool = False) -> List[Int]:
    var indices = List[Int](capacity=len(data))
    for i in range(len(data)):
        indices.append(i)
    if ordered:
        return indices^
    # Stable radix passes on 32-bit halves, low half first. Avoid
    # initializing bucket tables for small samples.
    if len(data) < 256:
        sort[stable=True](indices, lambda a, b {data}: data[a] < data[b])
    else:

        def low(i: Int) {data} -> UInt32:
            return UInt32(_float_rank_key(data[i]))

        def high(i: Int) {data} -> UInt32:
            return UInt32(_float_rank_key(data[i]) >> 32)

        integer_sort(indices, low)
        integer_sort(indices, high)
    return indices^


def _rank_scores(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> List[Float64]:
    var n = len(data)
    var indices = _rank_order(data)
    if data[indices[0]] == data[indices[n - 1]]:
        raise StatisticsError.constant_sample
    var scores = List[Float64](length=n, fill=0)
    var start = 0
    while start < n:
        var end = start + 1
        var value = data[indices[start]]
        while end < n and data[indices[end]] == value:
            end += 1
        # Twice the centered average rank for [start,end), formed
        # without the possibly overflowing intermediate start+end.
        var score = Float64(start - (n - end))
        for i in range(start, end):
            scores[indices[i]] = score
        start = end
    return scores^


def spearman_correlation(
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return Pearson correlation of average ranks, in [-1,1].

    Reject length mismatch, then empty input, nonfinite observations
    and a constant series, in that order. Equal finite values share the
    average of their one-based ranks, including either sign of zero.
    Both spans may alias and are read without mutation or retention.
    For n pairs of binary64 values, O(n) worst-case time and scratch.
    """
    var n = len(x)
    if n != len(y):
        raise StatisticsError.length_mismatch
    if not n:
        raise StatisticsError.insufficient_samples
    for i in range(n):
        if not isfinite(x[i]) or not isfinite(y[i]):
            raise StatisticsError.nonfinite_input
    var a = _rank_scores(x)
    var b = _rank_scores(y)
    var aa = _Compensated()
    var bb = _Compensated()
    var ab = _Compensated()
    for i in range(n):
        aa.add(a[i] * a[i])
        bb.add(b[i] * b[i])
        ab.add(a[i] * b[i])
    return _correlation_limit(ab.value() / sqrt(aa.value() * bb.value()))
