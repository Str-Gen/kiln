"""Compensated positive-stream summaries. See docs/positive-means.md."""

from std.collections import ImmSpan
from std.math import exp, isfinite, log
from ._compensated import _compensated_add


enum PositiveMeanError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid stream operation. Failed updates preserve the receiver."""

    case empty
    case sample
    case count


struct _Sum(ImplicitlyCopyable):
    var total: Float64
    var error: Float64

    def __init__(out self):
        self.total = 0
        self.error = 0

    def add(mut self, x: Float64):
        self.total, self.error = _compensated_add[1](self.total, self.error, x)

    def value(self) -> Float64:
        return self.total + self.error


struct GeometricMean(ImplicitlyCopyable):
    """Positive binary64 observations. Constant-size independent copies."""

    var _terms: _Sum
    var _n: Int
    var _low: Float64
    var _high: Float64

    def __init__(out self):
        """Start empty in O(1)."""
        self._terms = _Sum()
        self._n = 0
        self._low = Float64.max_finite
        self._high = 0

    def count(self) -> Int:
        """Return the number of accepted observations in O(1)."""
        return self._n

    def value(self) raises PositiveMeanError -> Float64:
        """Return the current mean in O(1), raising empty without data."""
        if self._n == 0:
            raise PositiveMeanError.empty
        if self._low == self._high:
            return self._low
        var result = exp(self._terms.value() / Float64(self._n))
        return min(self._high, max(self._low, result))

    def merge(mut self, other: Self) raises PositiveMeanError:
        """Combine in O(1) preserving other. Reject combined count overflow."""
        if other._n > Int.max - self._n:
            raise PositiveMeanError.count
        if other._n == 0:
            return
        if self._n == 0:
            self = other
            return
        self._terms.add(other._terms.total)
        self._terms.add(other._terms.error)
        self._n += other._n
        self._low = min(self._low, other._low)
        self._high = max(self._high, other._high)

    def _record(mut self, x: Float64, term: Float64):
        self._terms.add(term)
        self._low = min(self._low, x)
        self._high = max(self._high, x)
        self._n += 1

    def add(mut self, x: Float64) raises PositiveMeanError:
        """Append one finite positive sample in O(1), checking count."""
        if not isfinite(x) or x <= 0:
            raise PositiveMeanError.sample
        if self._n == Int.max:
            raise PositiveMeanError.count
        self._record(x, log(x))

    def add_all[
        width: Int = 4
    ](mut self, x: ImmSpan[Float64, _]) raises PositiveMeanError:
        """Append n borrowed observations atomically. O(n+1) time, O(width) scratch.

        Choose widths 1, 2, 4, 8 or 16. Empty does nothing. Require
        finite positive samples and a representable total count.
        """
        comptime assert width in (1, 2, 4, 8, 16), "invalid mean width"
        if len(x) > Int.max - self._n:
            raise PositiveMeanError.count
        var result = self
        var i = 0
        while len(x) - i >= width:
            # A complete block lies in the span, including offset inputs.
            var a = x.unsafe_ptr().unsafe_load[width=width](i)
            if not (isfinite(a) & a.gt(0)).reduce_and():
                raise PositiveMeanError.sample
            var terms = log(a)
            comptime for j in range(width):
                result._record(a[j], terms[j])
            i += width
        while i < len(x):
            result.add(x[i])
            i += 1
        self = result
