"""Sparsity measures, streaming reference SNR and blind moment estimates."""
from std.collections import ImmSpan
from std.math import inf, isfinite, log10, sqrt
from ._compensated import _compensated_add, _Compensated, _LaneTotals
from .sample_statistics import _center
from .signal_statistics import SignalToNoise, _peaks
from .statistics import RunningStats, StatisticsError, _check_stream_width


def _peak[
    width: Int
](values: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    _check_stream_width[width]()
    if len(values) < 2:
        raise StatisticsError.insufficient_samples
    return _peaks[width, False](values, values)[0]


def _gini[
    width: Int, sample: Bool
](values: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    _check_stream_width[width]()
    var n = len(values)
    if n < 2:
        raise StatisticsError.insufficient_samples
    var ordered = List[Float64](unsafe_uninit_length=n)
    var end = n - n % width
    var peak_lanes = SIMD[.float64, width](0)
    var valid = SIMD[.bool, width](fill=True)
    var dst = ordered.unsafe_ptr()
    for j in range(0, end, width):
        # SAFETY: the two spans have n cells and full blocks end at end.
        # Initialize every cell, including the tail, before validation.
        var v = abs(values.unsafe_ptr().unsafe_load[width=width](j))
        valid &= isfinite(v)
        peak_lanes = v.gt(peak_lanes).select(v, peak_lanes)
        dst.unsafe_store(j, v)
    var peak = peak_lanes.reduce_max()
    var ok = valid.reduce_and()
    for j in range(end, n):
        var v = abs(values[j])
        ordered[j] = v
        ok = ok and isfinite(v)
        peak = max(peak, v)
    if not ok:
        raise StatisticsError.nonfinite_input
    if peak == 0:
        return 0
    sort(ordered)
    # A gap at i separates i*(n-i) unordered pairs. Use consecutive
    # differences to avoid cancellation at nearly equal magnitudes.
    var gaps = _Compensated()
    var weight = _Compensated()
    weight.add(ordered[0] / peak)
    var i = 1
    comptime if width > 1:
        var g = _LaneTotals[width]()
        var a = _LaneTotals[width]()
        var ptr = ordered.unsafe_ptr()
        var ids = SIMD[.float64, width](0)
        for k in range(width):
            ids[k] = Float64(k + 1)
        while i <= n - width:
            # SAFETY: i >= 1 and both adjacent blocks fit in the sorted copy.
            var x = ptr.unsafe_load[width=width](i)
            var lo = ptr.unsafe_load[width=width](i - 1)
            g.add(((x - lo) / peak) * (ids * (Float64(n) - ids)))
            a.add(x / peak)
            i += width
            ids += Float64(width)
        g.merge_into(gaps)
        a.merge_into(weight)
    while i < n:
        var x = ordered[i]
        gaps.add(((x - ordered[i - 1]) / peak) * (Float64(i) * Float64(n - i)))
        weight.add(x / peak)
        i += 1
    var scale = Float64(n - Int(sample))
    return min(1.0, gaps.value() / (weight.value() * scale))


def absolute_gini[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Return population Gini of absolute values, zero for all zeros.

    Require at least two finite inputs. Sort a copy in O(n log n)
    time and O(n) space. Width 1, 2, 4 or 8 affects reduction order.
    """
    return _gini[width, False](values)


def sample_absolute_gini[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Compute absolute Gini with n/(n-1) correction and the same domain."""
    return _gini[width, True](values)


def hoyer_sparsity[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Return normalized sparsity between zero and one.

    Borrow at least two finite observations of nonzero total power.
    Width is 1, 2, 4 or 8. O(n) work and O(width) scratch.
    """
    var peak = _peak[width](values)
    if peak == 0:
        raise StatisticsError.zero_power
    var a = _LaneTotals[width]()
    var b = _LaneTotals[width]()
    var end = len(values) - len(values) % width
    for i in range(0, end, width):
        # SAFETY: only complete blocks within the immutable span.
        var v = abs(values.unsafe_ptr().unsafe_load[width=width](i)) / peak
        a.add(v)
        b.add(v * v)
    var first = _Compensated()
    var second = _Compensated()
    a.merge_into(first)
    b.merge_into(second)
    for i in range(end, len(values)):
        var v = abs(values[i]) / peak
        first.add(v)
        second.add(v * v)
    var root = sqrt(Float64(len(values)))
    return min(
        1.0,
        max(0.0, (root - first.value() / sqrt(second.value())) / (root - 1)),
    )


def _ratio(
    signal: Float64, noise: Float64
) raises StatisticsError -> SignalToNoise:
    if signal == 0:
        if noise == 0:
            raise StatisticsError.zero_power
        return SignalToNoise(0, -inf[.float64]())
    if noise == 0:
        return SignalToNoise(inf[.float64](), inf[.float64]())
    var ratio = signal / noise
    if isfinite(ratio) and ratio >= 2.2250738585072014e-308:
        return SignalToNoise(ratio, 10 * log10(ratio))
    return SignalToNoise(ratio, 10 * (log10(signal) - log10(noise)))


@inline(.always)
def _noise[
    width: Int
](
    signal: SIMD[.float64, width], received: SIMD[.float64, width]
) raises StatisticsError -> SIMD[.float64, width]:
    if not isfinite(received).reduce_and():
        raise StatisticsError.nonfinite_input
    var d = signal - received
    var sq = d * d
    if (sq.eq(0) & d.ne(0)).reduce_or():
        raise StatisticsError.arithmetic_overflow
    return sq


struct CenteredSNR(Copyable, Movable):
    """Mergeable mean-invariant oracle SNR using unscaled energies.

    Center the clean signal only. Maintain finite centered and residual
    sums of squares and an exact count through 2**53. Constant space.
    Failed operations leave the receiver unchanged.
    """

    var _stats: RunningStats
    var _sum: Float64
    var _error: Float64

    def __init__(out self):
        """Start empty."""
        self._stats = RunningStats()
        self._sum = 0
        self._error = 0

    def count(self) -> Int:
        """Return the number of accepted pairs."""
        return self._stats.count()

    def reset(mut self):
        """Discard all pairs."""
        self = Self()

    def result(self) raises StatisticsError -> SignalToNoise:
        """Require one pair and nonzero energy in at least one component."""
        if not self.count():
            raise StatisticsError.insufficient_samples
        return _ratio(self._stats._m2, self._sum + self._error)

    def _add(mut self, noise: Float64) raises StatisticsError:
        self._sum, self._error = _compensated_add[1](
            self._sum, self._error, noise
        )
        if not isfinite(self._sum + self._error):
            raise StatisticsError.arithmetic_overflow

    def update(
        mut self, signal: Float64, received: Float64
    ) raises StatisticsError:
        """Append a finite signal and measurement in O(1) time."""
        var new = self.copy()
        new._stats.update(signal)
        if new._stats._m2 == 0 and signal != new._stats._anchor:
            raise StatisticsError.arithmetic_overflow
        new._add(_noise[1](signal, received))
        self = new^

    def merge(mut self, other: Self) raises StatisticsError:
        """Combine two streams in O(1) time, preserving the other summary."""
        var new = self.copy()
        new._stats.merge(other._stats)
        if (
            self.count()
            and other.count()
            and new._stats._m2 == 0
            and self._stats._anchor != other._stats._anchor
        ):
            raise StatisticsError.arithmetic_overflow
        new._add(other._sum)
        new._add(other._error)
        self = new^

    def update_all[
        width: Int = 1
    ](
        mut self, signal: ImmSpan[Float64, _], received: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Merge equal finite spans in O(n) time with O(width) scratch.

        Width 1, 2, 4 or 8 controls reduction order. Empty spans are
        accepted. Both inputs can alias and no references escape.
        """
        _check_stream_width[width]()
        if len(signal) != len(received):
            raise StatisticsError.length_mismatch
        if not len(signal):
            return
        var batch = Self()
        batch._stats.update_all[width](signal)
        if batch._stats._m2 == 0:
            for x in signal:
                if x != signal[0]:
                    raise StatisticsError.arithmetic_overflow
        var end = len(signal) - len(signal) % width
        var lanes = _LaneTotals[width]()
        for i in range(0, end, width):
            # SAFETY: equal-length live spans and full blocks before end.
            var x = signal.unsafe_ptr().unsafe_load[width=width](i)
            var y = received.unsafe_ptr().unsafe_load[width=width](i)
            lanes.add(_noise[width](x, y))
        var total = _Compensated()
        lanes.merge_into(total)
        for i in range(end, len(signal)):
            total.add(_noise[1](signal[i], received[i]))
        batch._add(total.value())
        self.merge(batch)


def _fit(
    k: Float64, signal: Float64, noise: Float64
) raises StatisticsError -> SignalToNoise:
    # Let r = S/N. Then k*(r+1)^2 = ks*r^2 + 6*r + kn.
    # Work in r directly to avoid subtracting two almost equal powers.
    var a = k - signal
    var b = k - 3
    var c = k - noise
    var result = Float64(0)
    if a == 0:
        if b != 0:
            result = -c / (2 * b)
    else:
        var scale = max(abs(a), max(abs(b), abs(c)))
        a /= scale
        b /= scale
        c /= scale
        var discriminant = b * b - a * c
        if discriminant >= 0:
            var root = sqrt(discriminant)
            var q = -b - root if b >= 0 else -b + root
            if q != 0:
                result = max(q / a, c / q)
    if not isfinite(result) or result <= 0:
        raise StatisticsError.invalid_fit
    return _ratio(result, 1)


def m2m4_snr[
    width: Int = 1
](
    noisy: ImmSpan[Float64, _],
    signal_kurtosis: Float64 = 1,
    noise_kurtosis: Float64 = 3,
) raises StatisticsError -> SignalToNoise:
    """Estimate SNR from the centered second and fourth moments.

    Require at least two finite, nonconstant observations and finite
    population kurtoses of at least one. Return the largest finite positive
    solution or raise invalid_fit for a missing or indeterminate fit.
    Use O(n) time and O(width) scratch with width 1, 2, 4 or 8.
    """
    _check_stream_width[width]()
    if len(noisy) < 2:
        raise StatisticsError.insufficient_samples
    if not isfinite(signal_kurtosis) or not isfinite(noise_kurtosis):
        raise StatisticsError.nonfinite_input
    if signal_kurtosis < 1 or noise_kurtosis < 1:
        raise StatisticsError.invalid_fit
    var center = _center[width](noisy)
    var squares = _LaneTotals[width]()
    var fourths = _LaneTotals[width]()
    var end = len(noisy) - len(noisy) % width
    for i in range(0, end, width):
        # SAFETY: the complete block at i ends no later than end.
        var x = noisy.unsafe_ptr().unsafe_load[width=width](i)
        var v = (x - center.anchor) / center.radius - center.mean
        var p = v * v
        squares.add(p)
        fourths.add(p * p)
    var second = _Compensated()
    var fourth = _Compensated()
    squares.merge_into(second)
    fourths.merge_into(fourth)
    for i in range(end, len(noisy)):
        var d = center.deviation(noisy[i])
        second.add(d * d)
        fourth.add((d * d) * (d * d))
    var m = second.value()
    var k = (fourth.value() * Float64(len(noisy))) / (m * m)
    return _fit(k, signal_kurtosis, noise_kurtosis)
