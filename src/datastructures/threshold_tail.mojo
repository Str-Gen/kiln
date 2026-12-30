"""Strict threshold statistics. See docs/threshold-tails.md."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import abs, isfinite
from ._exact_products import _Bins, _Factor, _add_product, _magnitude
from ._weight_grid import _integer_weight
from .summation_condition import _Digits, _accumulate, _integer
from ._lane_mask import _lane_mask
from .big_integer import BigInt
from .big_rational import _ratio_to_float64
from .statistics import StatisticsError


def _packed[n: Int](var bins: Array[Int128, n], lo: Int) -> BigInt:
    # Remove common zero digits before allocating wide integers.
    var (negative, hi) = _magnitude(bins)
    if not bins[hi]:
        return BigInt()
    var total = _integer(bins, lo, hi)
    total._negative = negative
    return total^


def _rounded(
    numerator: BigInt, denominator: BigInt, power: Int
) raises StatisticsError -> Float64:
    var value = _ratio_to_float64(numerator, denominator, power)
    if not isfinite(value):
        raise StatisticsError.arithmetic_overflow
    return value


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
    var _total: _Digits
    var _square: _Bins
    var _lo: Int

    def __init__(out self, threshold: Float64) raises StatisticsError:
        """Start empty. Reject a nonfinite threshold."""
        if not isfinite(threshold):
            raise StatisticsError.nonfinite_input
        self._threshold = threshold
        self._n = 0
        self._k = 0
        self._total = _Digits(fill=0)
        self._square = _Bins(fill=0)
        self._lo = (
            _Factor(self._threshold).shift // 60 if self._threshold else 34
        )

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
        self._total = _Digits(fill=0)
        self._square = _Bins(fill=0)
        self._lo = (
            _Factor(self._threshold).shift // 60 if self._threshold else 34
        )

    def _capacity(self, n: Int) raises StatisticsError:
        if n > Int.max - self._n:
            raise StatisticsError.count_overflow

    def _accept(mut self, x: Float64):
        self._k += 1
        if x:
            var f = _Factor(x)
            var (i, _, _) = _accumulate(self._total, f)
            self._lo = min(self._lo, i)
            _add_product(self._square, f, f, 1)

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
        """Combine counts and moments in O(1), borrowing the other state.

        Require equal thresholds or raise invalid_rule. Reject count
        overflow. A matching empty state is an identity.
        """
        if self._threshold != other._threshold:
            raise StatisticsError.invalid_rule
        self._capacity(other._n)
        self._k += other._k
        self._n += other._n
        self._lo = min(self._lo, other._lo)
        for i in range(len(self._total)):
            self._total[i] += other._total[i]
        for i in range(len(self._square)):
            self._square[i] += other._square[i]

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

    def _sum(self) raises StatisticsError -> BigInt:
        if not self._k:
            raise StatisticsError.insufficient_samples
        return _packed(self._total.copy(), self._lo)

    def _unit(self) -> Int:
        return 60 * self._lo - 1074

    def _excess(self, total: BigInt) -> BigInt:
        var cut = _integer_weight(abs(self._threshold), 60 * self._lo)
        var mass = cut * BigInt(self._k)
        if self._threshold < 0:
            mass = -mass
        comptime if Self.upper:
            return total - mass
        else:
            return mass - total

    def _scatter(self, total: BigInt) -> BigInt:
        # Positive exactly when at least two selected values differ.
        var q = _packed(self._square.copy(), 2 * self._lo)
        return BigInt(self._k) * q - total * total

    def conditional_mean(self) raises StatisticsError -> Float64:
        """Mean of the selected levels, rounded once in O(1).

        No peaks raises insufficient_samples. No update or input mutation.
        """
        return _rounded(self._sum(), BigInt(self._k), self._unit())

    def mean_excess(self) raises StatisticsError -> Float64:
        """Mean positive distance from the cutoff in O(1), rounded once.

        No peaks raises insufficient_samples. Raise arithmetic_overflow
        only for a nonfinite result. No input or history mutation.
        """
        return _rounded(
            self._excess(self._sum()), BigInt(self._k), self._unit()
        )

    def excess_variance(self) raises StatisticsError -> Float64:
        """Population variance of the excesses in O(1), rounded once.

        A singleton gives zero. Same errors and ownership as mean_excess.
        """
        var k = BigInt(self._k)
        return _rounded(self._scatter(self._sum()), k * k, 2 * self._unit())

    def fit(self) raises StatisticsError -> ParetoTail[Self.upper]:
        """Fit excesses by population moments in bounded time and space.

        Return an independent model with the empirical tail rate.
        Require at least two peaks and nonzero variance, raising
        insufficient_samples or constant_sample. Reject a nonfinite
        rounded parameter with arithmetic_overflow. No mutation.
        """
        if self._k < 2:
            raise StatisticsError.insufficient_samples
        var total = self._sum()
        var d = self._scatter(total)
        if not d:
            raise StatisticsError.constant_sample
        var e = self._excess(total)
        var square = e * e
        var twice = d + d
        var shape = _rounded(d - square, twice, 0)
        var scale = _rounded(
            e * (d + square), twice * BigInt(self._k), self._unit()
        )
        return ParetoTail[Self.upper](
            self._threshold, self.rate(), shape, scale
        )


struct ParetoTail[upper: Bool = True](ImplicitlyCopyable):
    """Generalized Pareto excess model with a separate peak probability.

    The default upper side models distance above the threshold.
    Lower tails use positive shortfalls. Scalar operations use O(1)
    time and space. Instances are self-contained values.
    """

    var _threshold: Float64
    var _rate: Float64
    var _shape: Float64
    var _scale: Float64

    def __init__(
        out self,
        threshold: Float64,
        rate: Float64,
        shape: Float64,
        scale: Float64,
    ) raises StatisticsError:
        """Require finite parameters, rate in (0,1] and positive scale.

        Reject a nonfinite cutoff with nonfinite_input, invalid rate
        with invalid_probability and invalid shape or scale with invalid_fit.
        Zero shape gives the exponential limit.
        """
        if not isfinite(threshold):
            raise StatisticsError.nonfinite_input
        if not (rate > 0 and rate <= 1):
            raise StatisticsError.invalid_probability
        if not isfinite(shape) or not isfinite(scale) or scale <= 0:
            raise StatisticsError.invalid_fit
        self._threshold = threshold
        self._rate = rate
        self._shape = shape
        self._scale = scale

    def threshold(self) -> Float64:
        """Original cutoff, including its sign for lower tails."""
        return self._threshold

    def rate(self) -> Float64:
        """Unconditional probability assigned to the fitted side."""
        return self._rate

    def shape(self) -> Float64:
        """Generalized Pareto shape of the positive excesses."""
        return self._shape

    def scale(self) -> Float64:
        """Positive conditional scale in the observation units."""
        return self._scale
