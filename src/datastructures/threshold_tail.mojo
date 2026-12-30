"""Strict threshold statistics. See docs/threshold-tails.md."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import isfinite
from ._lane_mask import _lane_mask
from .big_integer import BigInt
from .big_rational import _ratio_to_float64
from .statistics import StatisticsError


def _beyond[upper: Bool](value: Float64, threshold: Float64) -> Bool:
    comptime if upper:
        return value > threshold
    else:
        return value < threshold


def _scan[
    upper: Bool, width: Int
](
    xs: ImmSpan[Float64, _], threshold: Float64, accept: Some[def(Float64)]
) raises StatisticsError:
    comptime assert width in (1, 2, 4, 8, 16), "invalid threshold width"
    var i = 0
    comptime if width > 1:
        while len(xs) - i >= width:
            # The entire unaligned block is inside the borrowed span.
            var x = xs.unsafe_ptr().unsafe_load[width=width](i)
            if not isfinite(x).reduce_and():
                raise StatisticsError.nonfinite_input
            var bits = _lane_mask[width](
                x.gt(threshold) if upper else x.lt(threshold)
            )
            while bits:
                var j = Int(count_trailing_zeros(bits))
                accept(x[j])
                bits &= bits - 1
            i += width
    while i < len(xs):
        var x = xs[i]
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        if _beyond[upper](x, threshold):
            accept(x)
        i += 1


struct ThresholdTail[upper: Bool = True](Copyable, Movable, Sized):
    """Streaming observations strictly above or below a fixed threshold.

    Default to the upper side. Borrow inputs. Copies are independent.
    All failures are atomic. Fixed space for binary64 with Int counts.
    All scalar operations take O(1) time and space.
    """

    var _threshold: Float64
    var _n: Int
    var _k: Int

    def __init__(out self, threshold: Float64) raises StatisticsError:
        """Start empty. Reject a nonfinite threshold."""
        if not isfinite(threshold):
            raise StatisticsError.nonfinite_input
        self._threshold = threshold
        self._n = 0
        self._k = 0

    def threshold(self) -> Float64:
        """Return the chosen cutoff even on an empty state."""
        return self._threshold

    def count(self) -> Int:
        """Return the total number of observations including ties."""
        return self._n

    def __len__(self) -> Int:
        """Return the number strictly beyond the cutoff, initially zero."""
        return self._k

    def rate(self) raises StatisticsError -> Float64:
        """Round len/count once. Empty raises insufficient_samples."""
        if not self._n:
            raise StatisticsError.insufficient_samples
        if self._n <= 1 << 53:
            return Float64(self._k) / Float64(self._n)
        return _ratio_to_float64(BigInt(self._k), BigInt(self._n))

    def reset(mut self):
        """Clear all observations, preserving the threshold and direction."""
        self._n = 0
        self._k = 0

    def _capacity(self, n: Int) raises StatisticsError:
        if n > Int.max - self._n:
            raise StatisticsError.count_overflow

    def _accept(mut self, x: Float64):
        self._k += 1

    def update(mut self, value: Float64) raises StatisticsError:
        """Add a finite value, rejecting a full state first."""
        self._capacity(1)
        if not isfinite(value):
            raise StatisticsError.nonfinite_input
        if _beyond[Self.upper](value, self._threshold):
            self._accept(value)
        self._n += 1

    def update_all[
        width: Int = 4
    ](mut self, xs: ImmSpan[Float64, _]) raises StatisticsError:
        """Add n finite observations. Reject count overflow before values.

        O(1+n) time and O(1) scratch. Empty has no effect. Use width
        1, 2, 4, 8 or 16. No input aliases survive the call.
        """
        self._capacity(len(xs))
        var trial = self.copy()

        def add(x: Float64) {mut trial}:
            trial._accept(x)

        _scan[Self.upper, width](xs, self._threshold, add)
        trial._n += len(xs)
        self = trial^

    def merge(mut self, other: Self) raises StatisticsError:
        """Combine counts in O(1), borrowing the other state.

        Require equal thresholds or raise invalid_rule. Reject count
        overflow. A matching empty state is an identity.
        """
        if self._threshold != other._threshold:
            raise StatisticsError.invalid_rule
        self._capacity(other._n)
        self._k += other._k
        self._n += other._n

    def select[
        width: Int = 4
    ](self, xs: ImmSpan[Float64, _]) raises StatisticsError -> List[Float64]:
        """Own the k selected values from xs in original order.

        Independent of the stream history. Require all n inputs finite.
        Empty returns empty. O(1+n) work, O(1+k) output space. Choose
        width 1, 2, 4, 8 or 16. No partial result on failure.
        """
        var result = List[Float64]()

        def collect(x: Float64) {mut result}:
            result.append(x)

        _scan[Self.upper, width](xs, self._threshold, collect)
        return result^
