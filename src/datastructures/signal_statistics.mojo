"""Scale-safe signal-to-noise and peak-to-RMS measurements."""

from std.collections import ImmSpan
from std.math import frexp, inf, isfinite, log10, sqrt
from ._binary_scale import _rescale
from ._compensated import _Compensated, _LaneTotals
from ._inference import _check_width
from .sample_statistics import _Center, _center, _scaled_sum
from .statistics import StatisticsError


@fieldwise_init
struct SignalToNoise(ImplicitlyCopyable):
    """Owned power ratio and 10 log10 of the unrounded power ratio."""

    var ratio: Float64
    var decibels: Float64


def _direct_energy[
    width: Int, centered: Bool, crest: Bool
](signal: ImmSpan[Float64, _], received: ImmSpan[Float64, _]) -> Tuple[
    Float64, Float64
]:
    # Preconditions: equal nonempty spans. All observations enter
    # a sum of squares. A nonfinite value forces a validation pass.
    # Compensate between groups of at most 16 additions per lane.
    comptime block = 16
    var n = len(signal)
    var a = signal.unsafe_ptr()
    var b = received.unsafe_ptr()
    var anchor = signal[0] if centered else Float64(0)
    var ss = _Compensated()
    var ds = _Compensated()
    var sum = _Compensated()
    var peak = SIMD[.float64, width](0)
    var i = 0
    var ea = _LaneTotals[width]()
    var ed = _LaneTotals[width]()
    var uu = _LaneTotals[width]()
    while i <= n - width:
        var end = i + min(block, (n - i) // width) * width
        var energy = SIMD[.float64, width](0)
        var noise = SIMD[.float64, width](0)
        var offsets = SIMD[.float64, width](0)
        while i < end:
            # SAFETY: equal lengths and i+width <= end <= n.
            var x = a.unsafe_load[width=width, alignment=8](i)
            var dx = x - anchor
            energy = dx.fma(dx, energy)
            comptime if centered:
                offsets += dx
            comptime if crest:
                peak = abs(x).gt(peak).select(abs(x), peak)
            else:
                var d = x - b.unsafe_load[width=width, alignment=8](i)
                noise = d.fma(d, noise)
            i += width
        ea.add(energy)
        comptime if centered:
            uu.add(offsets)
        comptime if not crest:
            ed.add(noise)
    ea.merge_into(ss)
    comptime if centered:
        uu.merge_into(sum)
    comptime if not crest:
        ed.merge_into(ds)
    var top = peak.reduce_max()
    while i < n:
        var x = signal[i]
        var dx = x - anchor
        ss.add(dx * dx)
        comptime if centered:
            sum.add(dx)
        comptime if crest:
            top = max(top, abs(x))
        else:
            var d = x - received[i]
            ds.add(d * d)
        i += 1
    var power = ss.value()
    comptime if centered:
        var offset = sum.value()
        var adjusted = (-offset).fma(offset / Float64(n), power)
        # Fall back to the scaled centered pass when cancellation
        # would cost more than four bits.
        if not (adjusted >= power / 16):
            return 0, 0
        power = adjusted
    return power, top if crest else ds.value()


def _ordinary_energy(x: Float64) -> Bool:
    # Each ratio stays normal, and the sum of all possible underflow
    # contributions is negligible relative to either energy.
    return x >= Float64(1e-135) and x <= Float64(1e135)


def _peaks[
    width: Int, noise: Bool
](
    signal: ImmSpan[Float64, _], received: ImmSpan[Float64, _]
) raises StatisticsError -> Tuple[Float64, Float64]:
    var peak = Float64(0)
    var error = Float64(0)
    var i = 0
    comptime if width > 1:
        var a = signal.unsafe_ptr()
        var maxima = SIMD[.float64, width](0)
        var errors = SIMD[.float64, width](0)
        while i <= len(signal) - width:
            # SAFETY: both spans have the same length and the full
            # block is live. A residual may overflow here.
            var x = a.unsafe_load[width=width, alignment=8](i)
            if not isfinite(x).reduce_and():
                raise StatisticsError.nonfinite_input
            maxima = abs(x).gt(maxima).select(abs(x), maxima)
            comptime if noise:
                var y = received.unsafe_ptr().unsafe_load[
                    width=width, alignment=8
                ](i)
                if not isfinite(y).reduce_and():
                    raise StatisticsError.nonfinite_input
                var d = abs(x - y)
                errors = d.gt(errors).select(d, errors)
            i += width
        peak = maxima.reduce_max()
        comptime if noise:
            error = errors.reduce_max()
    while i < len(signal):
        var x = signal[i]
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        peak = max(peak, abs(x))
        comptime if noise:
            var y = received[i]
            if not isfinite(y):
                raise StatisticsError.nonfinite_input
            error = max(error, abs(x - y))
        i += 1
    return peak, error


def _energies[
    width: Int, halved: Bool
](
    signal: ImmSpan[Float64, _],
    received: ImmSpan[Float64, _],
    c: _Center,
    peak: Float64,
) -> Tuple[Float64, Float64]:
    # When any residual overflows, halve both inputs first. In that
    # case the largest scaled difference is in [0.5,1].
    var signal_power = _Compensated()
    var noise_power = _Compensated()
    var i = 0
    comptime if width > 1:
        var a = signal.unsafe_ptr()
        var b = received.unsafe_ptr()
        var aa = _LaneTotals[width]()
        var dd = _LaneTotals[width]()
        while i <= len(signal) - width:
            # SAFETY: the two spans have equal length and i+width fits.
            var x = a.unsafe_load[width=width, alignment=8](i)
            var y = b.unsafe_load[width=width, alignment=8](i)
            var u = (x - c.anchor) / c.radius - c.mean
            comptime if halved:
                x *= 0.5
                y *= 0.5
            var d = (x - y) / peak
            aa.add(u * u)
            dd.add(d * d)
            i += width
        aa.merge_into(signal_power)
        dd.merge_into(noise_power)
    while i < len(signal):
        var x = signal[i]
        var y = received[i]
        var u = c.deviation(x)
        comptime if halved:
            x *= 0.5
            y *= 0.5
        var d = (x - y) / peak
        signal_power.add(u * u)
        noise_power.add(d * d)
        i += 1
    return signal_power.value(), noise_power.value()


def oracle_snr[
    width: Int = 1, centered: Bool = False
](
    signal: ImmSpan[Float64, _], received: ImmSpan[Float64, _]
) raises StatisticsError -> SignalToNoise:
    """Compare clean power to squared residuals in O(n) time and O(width) space.

    Borrow equal nonempty finite spans, allowing aliasing. Centering
    removes the clean signal's mean only from the numerator. Reject
    zero over zero. Exact zero numerator or denominator yields negative
    or positive infinite dB. For two positive powers dB remains finite
    even if the linear ratio underflows or overflows. Width is 1, 2, 4 or 8.
    """
    _check_width[width]()
    if len(signal) != len(received):
        raise StatisticsError.length_mismatch
    if not len(signal):
        raise StatisticsError.insufficient_samples
    var (p, q) = _direct_energy[width, centered, False](signal, received)
    if _ordinary_energy(p) and _ordinary_energy(q):
        var raw_ratio = p / q
        return SignalToNoise(raw_ratio, 10 * log10(raw_ratio))
    var (peak, error) = _peaks[width, True](signal, received)
    var c = _Center(0, peak, 0)
    comptime if centered:
        c = _center[width, True](signal)
    if c.radius == 0:
        if error == 0:
            raise StatisticsError.zero_power
        return SignalToNoise(0, -inf[.float64]())
    if error == 0:
        return SignalToNoise(inf[.float64](), inf[.float64]())
    var powers: Tuple[Float64, Float64]
    var half = not isfinite(error)
    if half:
        error = Float64.max_finite
        powers = _energies[width, True](signal, received, c, error)
    else:
        powers = _energies[width, False](signal, received, c, error)
    var a = frexp(c.radius)
    var b = frexp(error)
    var factor = a[0] / b[0]
    var unit = factor * factor * (powers[0] / powers[1])
    var exponent = 2 * (Int(a[1]) - Int(b[1]) - Int(half))
    var ratio = _rescale(unit, exponent)
    if isfinite(ratio) and ratio >= Float64(2.2250738585072014e-308):
        return SignalToNoise(ratio, 10 * log10(ratio))
    var db = 10 * (log10(unit) + Float64(exponent) * log10(Float64(2)))
    return SignalToNoise(ratio, db)


def crest_factor[
    width: Int = 1
](signal: ImmSpan[Float64, _]) raises StatisticsError -> Float64:
    """Return max absolute value divided by RMS for nonzero finite data.

    Borrow a nonempty span without mutation or retention. Use O(n)
    time and O(width) space. Width is 1, 2, 4 or 8.
    """
    _check_width[width]()
    if not len(signal):
        raise StatisticsError.insufficient_samples
    var (p, q) = _direct_energy[width, False, True](signal, signal)
    if _ordinary_energy(p):
        return max(Float64(1), q / sqrt(p / Float64(len(signal))))
    var (peak, _) = _peaks[width, False](signal, signal)
    if not peak:
        raise StatisticsError.zero_power
    var power = _scaled_sum[width, True](signal, 0, peak, 0)
    return sqrt(Float64(len(signal)) / power)
