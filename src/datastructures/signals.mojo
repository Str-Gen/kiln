"""Checked scalar signal processing. See docs/signals.md."""

from std.collections import ImmSpan
from std.math import isfinite


union SignalError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid samples, filter state or arithmetic outside finite Float64."""

    case invalid_history()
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
