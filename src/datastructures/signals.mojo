"""Checked scalar signal processing. See docs/signals.md."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from std.sys import size_of
from ._compensated import _Compensated
from ._exact_products import _Bins, _Factor, _add_product, _round_products


union SignalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples, filter state or arithmetic outside finite Float64."""

    case invalid_history()
    case invalid_rate()
    case invalid_frame()
    case output_too_large()
    case empty_template()
    case zero_energy(Int)
    case nonfinite_input()
    case arithmetic_failure()


def _validate(x: ImmSpan[Float64, _]) raises SignalError:
    for v in x:
        if not isfinite(v):
            raise SignalError.nonfinite_input()


def _copy_finite(x: ImmSpan[Float64, _]) raises SignalError -> List[Float64]:
    _validate(x)
    var values = List[Float64](capacity=len(x))
    values.extend(x)
    return values^


struct _Delay(Copyable, Movable):
    """Fixed ring. The oldest slot is also the next one to overwrite."""

    var values: List[Float64]
    var oldest: Int

    def __init__(
        out self, depth: Int, initial: ImmSpan[Float64, _]
    ) raises SignalError:
        if len(initial) != depth:
            raise SignalError.invalid_history()
        self.values = _copy_finite(initial)
        self.oldest = 0

    def reset(mut self, data: ImmSpan[Float64, _]) raises SignalError:
        if len(data) != len(self.values):
            raise SignalError.invalid_history()
        _validate(data)
        for i in range(len(data)):
            self.values[i] = data[i]
        self.oldest = 0

    def previous(self, age: Int) -> Float64:
        # Age one is the sample just before the current chunk.
        var index = self.oldest - age
        if index < 0:
            index += len(self.values)
        return self.values[index]

    def snapshot(self) -> List[Float64]:
        var out_values = List[Float64](capacity=len(self.values))
        out_values.extend(self.values[self.oldest :])
        out_values.extend(self.values[: self.oldest])
        return out_values^

    def advance(mut self, x: ImmSpan[Float64, _]):
        # A long chunk replaces all prior samples. Skip its unused prefix.
        var depth = len(self.values)
        for i in range(max(0, len(x) - depth), len(x)):
            self.values[self.oldest] = x[i]
            self.oldest += 1
            if self.oldest == depth:
                self.oldest = 0


def _filtered_sample(
    taps: ImmSpan[Float64, _],
    x: ImmSpan[Float64, _],
    index: Int,
    past: _Delay,
) raises SignalError -> Float64:
    var total = Float64(0)
    var split = min(len(taps), index + 1)
    for j in range(split):
        total = taps[j].fma(x[index - j], total)
    for j in range(split, len(taps)):
        total = taps[j].fma(past.previous(j - index), total)
    if not isfinite(total):
        raise SignalError.arithmetic_failure()
    return total


struct FIRFilter(Copyable, Movable, Sized):
    """Causal FIR filter with independent O(m+1) state copies."""

    var _taps: List[Float64]
    var _delay: _Delay

    def __init__(
        out self, taps: ImmSpan[Float64, _], history: ImmSpan[Float64, _]
    ) raises SignalError:
        """Copy m finite taps and max(m-1,0) prior samples, oldest first.

        Tap zero multiplies the current sample. O(m+1) time and storage.
        """
        self._delay = _Delay(max(len(taps) - 1, 0), history)
        self._taps = _copy_finite(taps)

    def __len__(self) -> Int:
        """Return the number of taps, including zero, in O(1)."""
        return len(self._taps)

    def history(self) -> List[Float64]:
        """Copy the prior samples in chronological order in O(m+1)."""
        return self._delay.snapshot()

    def reset(mut self, history: ImmSpan[Float64, _]) raises SignalError:
        """Replace history from max(m-1,0) finite samples, oldest first.

        Use O(m+1) time and constant scratch. Preserve state on rejection.
        """
        self._delay.reset(history)

    def feed(
        mut self, samples: ImmSpan[Float64, _]
    ) raises SignalError -> List[Float64]:
        """Filter n finite samples into a fresh list and advance history.

        Accumulate in increasing tap order with fused multiply-add. Empty
        taps give zeros. Empty input changes nothing. Nonfinite sums or
        inputs leave history unchanged. O(1+n(m+1)) work, O(1) scratch
        beyond n owned outputs. Borrow the input for this call only.
        """
        _validate(samples)
        var y = List[Float64](capacity=len(samples))
        for i in range(len(samples)):
            y.append(_filtered_sample(self._taps, samples, i, self._delay))
        self._delay.advance(samples)
        return y^


enum ZeroEnergy(Equatable, ImplicitlyCopyable, Writable):
    """Policy for a lag with no measurable energy in either operand."""

    case zero
    case reject


def _prepare_window(
    samples: ImmSpan[Float64, _], centered: Bool, mut work: List[Float64]
) -> Float64:
    # Normalize scale before taking products. In centered mode subtract
    # a shared origin before averaging. A same-sign difference is finite
    # and preserves small gaps near large offsets.
    var peak = Float64(0)
    for x in samples:
        peak = max(peak, abs(x))
    if peak == 0:
        return 0
    var mean = Float64(0)
    if centered:
        var anchor = samples[0]
        var total = _Compensated()
        for i in range(len(samples)):
            var x = samples[i]
            if (anchor < 0) == (x < 0):
                work[i] = (x - anchor) / peak
            else:
                work[i] = x / peak - anchor / peak
            total.add(work[i])
        mean = total.value() / Float64(len(samples))
    else:
        for i in range(len(samples)):
            work[i] = samples[i] / peak
    var energy = _Compensated()
    for i in range(len(samples)):
        work[i] -= mean
        energy.add(work[i] * work[i])
    return energy.value()


def normalized_cross_correlation(
    signal: ImmSpan[Float64, _],
    pattern: ImmSpan[Float64, _],
    *,
    centered: Bool = False,
    zero_energy: ZeroEnergy = ZeroEnergy.zero,
) raises SignalError -> List[Float64]:
    """Compute one cosine similarity at each fully overlapping lag.

    Optionally subtract the respective means. Borrow finite n and m
    samples unchanged, requiring m>0. Return an empty list for n<m.
    A zero denominator gives zero or a typed error at the first such
    lag. With k valid lags use O(n+m+k*m) work and O(m) scratch beyond
    k owned scores. No partial result is exposed on error.
    """
    var m = len(pattern)
    if m == 0:
        raise SignalError.empty_template()
    _validate(signal)
    _validate(pattern)
    if len(signal) < m:
        return List[Float64]()
    var count = len(signal) - m + 1
    var template = List[Float64](length=m, fill=0)
    var window = List[Float64](length=m, fill=0)
    var energy = _prepare_window(pattern, centered, template)
    var result = List[Float64](capacity=count)
    for lag in range(count):
        var local_energy = _prepare_window(
            signal[lag : lag + m], centered, window
        )
        if energy == 0 or local_energy == 0:
            if zero_energy == ZeroEnergy.reject:
                raise SignalError.zero_energy(lag)
            result.append(0)
            continue
        var dot = _Compensated()
        for i in range(m):
            dot.add(window[i] * template[i])
        var score = dot.value() / sqrt(energy * local_energy)
        result.append(max(Float64(-1), min(Float64(1), score)))
    return result^


@fieldwise_init
struct SignalFrame(Equatable, ImplicitlyCopyable):
    """Owned frame indices and scalar features. No samples are retained."""

    var start: Int
    var length: Int
    var energy: Float64
    var zero_crossings: Int
    var zero_crossing_rate: Float64


def short_time_features(
    samples: ImmSpan[Float64, _],
    width: Int,
    hop: Int,
    *,
    include_partial: Bool = True,
) raises SignalError -> List[SignalFrame]:
    """Return one owned record per hop, with checked sum of squares.

    Require finite input and positive width and hop. Keep all nonempty
    clipped frames by default. Omit incomplete frames when requested.
    Ignore signed zeros in counting sign changes. Divide by length-1
    or return zero for a singleton. Empty input yields no frames.
    Reject size or energy overflow without exposing partial output.
    For n inputs and s visits, use O(1+n+s) time and O(1) scratch.
    """
    if width <= 0 or hop <= 0:
        raise SignalError.invalid_frame()
    _validate(samples)
    var last = len(samples) - (1 if include_partial else width)
    if last < 0:
        return List[SignalFrame]()
    var count = 1 + last // hop
    if count > Int.max // size_of[SignalFrame]():
        raise SignalError.output_too_large()
    var frames = List[SignalFrame](capacity=count)
    for k in range(count):
        var first = k * hop
        var length = min(width, len(samples) - first)
        var bins = _Bins(fill=0)
        var crossings = 0
        var previous = Float64(0)
        for i in range(first, first + length):
            var x = samples[i]
            if x != 0:
                if previous != 0 and (x < 0) != (previous < 0):
                    crossings += 1
                previous = x
                var factor = _Factor(x)
                _add_product(bins, factor, factor, 1)
        var energy = _round_products(bins)
        if not isfinite(energy):
            raise SignalError.arithmetic_failure()
        var rate = Float64(crossings) / Float64(max(length - 1, 1))
        frames.append(SignalFrame(first, length, energy, crossings, rate))
    return frames^


comptime _RateIndex = SIMD[DType.int128, 1]


struct RationalResampler(Copyable, Movable):
    """Streaming polyphase FIR. Copies own independent banks and state."""

    var _bank: List[List[Float64]]
    var _down: Int
    var _next: Int
    var _delay: _Delay

    def __init__(
        out self,
        bank: ImmSpan[List[Float64], _],
        down: Int,
        history: ImmSpan[Float64, _],
    ) raises SignalError:
        """Copy L>0 rows and require M=down>0. Row p holds h[p+jL].

        Rows may be empty. Require finite values and exactly one fewer
        history samples than the longest nonempty row, or zero when all
        rows are empty. Oldest sample first. With T taps use O(L+T) time
        and space. Borrow inputs without mutation.
        """
        if len(bank) == 0 or down <= 0:
            raise SignalError.invalid_rate()
        var depth = 0
        var rows = List[List[Float64]](capacity=len(bank))
        for row in bank:
            depth = max(depth, len(row) - 1)
            rows.append(_copy_finite(row))
        self._bank = rows^
        self._down = down
        self._next = 0
        self._delay = _Delay(depth, history)

    def history(self) -> List[Float64]:
        """Copy the d retained samples in chronological order in O(d+1)."""
        return self._delay.snapshot()

    def until_next(self) -> Int:
        """Return the next high-rate offset in [0,M) in O(1)."""
        return self._next

    def reset(mut self, history: ImmSpan[Float64, _]) raises SignalError:
        """Replace d finite history samples and reset the next offset.

        O(d+1) time and constant scratch. Invalid input preserves state.
        """
        self._delay.reset(history)
        self._next = 0

    def feed(
        mut self, samples: ImmSpan[Float64, _]
    ) raises SignalError -> List[Float64]:
        """Borrow n finite values and return k decimated causal outputs.

        Include times before nL only. No tail or extra gain. Empty chunks
        leave state unchanged. Reject size and arithmetic overflow before
        committing any change. O(1+n+k+J) time for J selected coefficients,
        O(1) scratch beyond k fresh values.
        """
        _validate(samples)
        var up = _RateIndex(len(self._bank))
        var stride = _RateIndex(self._down)
        var end = _RateIndex(len(samples)) * up
        var time = _RateIndex(self._next)
        var count = _RateIndex(0)
        if time < end:
            count = 1 + (end - 1 - time) // stride
        if count > _RateIndex(Int.max // size_of[Float64]()):
            raise SignalError.output_too_large()
        var values = List[Float64](capacity=Int(count))
        for _ in range(Int(count)):
            var index = Int(time // up)
            var phase = Int(time % up)
            values.append(
                _filtered_sample(self._bank[phase], samples, index, self._delay)
            )
            time += stride
        self._delay.advance(samples)
        self._next = Int(time - end)
        return values^
