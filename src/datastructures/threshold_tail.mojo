"""Strict threshold statistics. See docs/threshold-tails.md."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import (
    abs,
    isfinite,
    exp,
    expm1,
    floor,
    frexp,
    ldexp,
    inf,
    isnan,
    log,
    log1p,
)
from ._binary_scale import _Wide
from ._special import _wide_exp, _special_width
from .positive_distributions import _log_ratio
from ._exact_products import (
    _Bins,
    _Factor,
    _add_product,
    _magnitude,
    _scaled_products,
)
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


def _threshold_width[width: Int]():
    comptime assert width in (1, 2, 4, 8, 16), "invalid threshold width"


def _scan[
    upper: Bool, width: Int
](
    xs: ImmSpan[Float64, _], threshold: Float64, accept: Some[def(Float64)]
) raises StatisticsError:
    _threshold_width[width]()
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

    def _grid[
        width: Int
    ](mut self, xs: ImmSpan[Float64, _]) raises StatisticsError -> Bool:
        # A complete multiple of width, 64..4096 observations. Estimate
        # a binary unit from a prefix. It only chooses a candidate.
        comptime V = SIMD[DType.float64, width]
        var p = xs.unsafe_ptr()
        var high = V(0)
        for i in range(0, 32, width):
            high = max(high, abs(p.unsafe_load[width=width](i)))
        var peak = high.reduce_max()
        if not isfinite(peak):
            raise StatisticsError.nonfinite_input
        var unit = max(-1000, min(1000, Int(frexp(peak)[1]) - 16))
        var multiplier = V(ldexp(Float64(1), Int32(-unit)))
        var total = V(0)
        var square = V(0)
        var count = 0
        for i in range(0, len(xs), width):
            var x = p.unsafe_load[width=width](i)
            if not isfinite(x).reduce_and():
                raise StatisticsError.nonfinite_input
            var take = x.gt(self._threshold) if Self.upper else x.lt(
                self._threshold
            )
            var hit = take.select(x, V(0))
            var v = hit * multiplier
            # Only exact small integers qualify. Reject nonzero terms
            # scaled to zero. At most 4096 squares of size <= 2^40.
            var ok = abs(v).le(1048576) & v.eq(floor(v)) & (v.ne(0) | hit.eq(0))
            if not ok.reduce_and():
                return False
            total += v
            square += v * v
            count += take.reduce_bit_count()
        # Commit only after every input and the grid have been checked.
        self._k += count
        var q = square.reduce_add()
        if q:
            self._lo = min(self._lo, (1022 + unit) // 60)
            var s = total.reduce_add()
            if s:
                var a = _Factor(s)
                a.shift += unit
                _ = _accumulate(self._total, a)
            var b = _Factor(q)
            var c = _Factor(1)
            b.shift += unit
            c.shift += unit
            _add_product(self._square, b, c, 1)
        return True

    def update_all[
        width: Int = 4
    ](mut self, xs: ImmSpan[Float64, _]) raises StatisticsError:
        """Add n finite observations. Reject count overflow before values.

        O(1+n) time and O(1) scratch. Empty has no effect. Use width
        1, 2, 4, 8 or 16. No input aliases survive the call.
        """
        _threshold_width[width]()
        self._capacity(len(xs))
        var trial = self.copy()
        var i = 0
        comptime if width > 1:
            while len(xs) - i >= 64:
                var n = min(4096, (len(xs) - i) // width * width)
                if not trial._grid[width](xs[i : i + n]):
                    break
                i += n

        def add(x: Float64) {mut trial}:
            trial._accept(x)

        _scan[Self.upper, width](xs[i:], self._threshold, add)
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


def _wide_decay(t: Float64) -> _Wide:
    # Called only for |t| <= 2600. Keep the final exponent separate
    # until after multiplication by the possibly very small scale.
    var root = _Wide(exp(t * 0.25))
    var half = root * root
    return half * half


def _remainder(scale: Float64, shape: Float64, x: Float64, u: Float64) -> _Wide:
    # scale + shape*(x-u) can nearly cancel at a bounded endpoint.
    # Preserve the subtraction error as well as both product residuals.
    var bins = _Bins(fill=0)
    _add_product(bins, _Factor(scale), _Factor(1), 1)
    _add_product(bins, _Factor(shape), _Factor(x), 1)
    _add_product(bins, _Factor(shape), _Factor(u), -1)
    var (m, e) = _scaled_products(bins)
    return _Wide(m, e)


def _log_wide(x: _Wide) -> Float64:
    return log(x.fraction) + Float64(x.exponent) * 0.69314718055994530942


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

    @staticmethod
    def _orient(x: Float64) -> Float64:
        comptime if Self.upper:
            return x
        else:
            return -x

    def _edge(self, z: Float64) -> Float64:
        # Negative shape only. Work in the rising (possibly mirrored)
        # coordinate. Keep a small gap visible even if expm1 rounds to -1.
        var u = Self._orient(self._threshold)
        var mag = _Wide(-self._shape)
        var edge = _remainder(self._scale, -self._shape, u, 0) / mag
        if z < -2600:
            return Self._orient(edge.value())
        var gap = (_Wide(-self._scale) / mag) * _wide_decay(z)
        return Self._orient((edge + gap).value())

    def _direct_edge(self) -> Bool:
        # For -400 <= z < -0.5 these limits keep the product with the
        # cutoff finite and the gap numerator above the normal minimum.
        return (
            1e-100 <= self._scale <= 1e100
            and abs(self._threshold) <= 1e100
            and -1e100 <= self._shape < 0
        )

    def _bounded[
        w: Int
    ](self, z: SIMD[DType.float64, w]) -> SIMD[DType.float64, w]:
        comptime V = SIMD[DType.float64, w]
        var mag = -self._shape
        var edge = mag.fma(Self._orient(self._threshold), self._scale)
        var y = exp(z).fma(V(-self._scale), V(edge)) / V(mag)
        comptime if Self.upper:
            return y
        else:
            return -y

    def _limit(self) -> Float64:
        if self._shape < 0:
            return self._edge(-inf[.float64]())
        return Self._orient(inf[.float64]())

    def _ordinary[
        w: Int
    ](self, h: SIMD[DType.float64, w]) -> SIMD[DType.float64, w]:
        # h is log(rate / probability). Use a short series for
        # expm1(z)/z when z is tiny or even rounds to zero.
        comptime V = SIMD[DType.float64, w]
        var f = h
        if self._shape:
            var z = h * V(self._shape)
            f = (
                abs(z)
                .lt(1e-8)
                .select(h * (1 + 0.5 * z), expm1(z) / V(self._shape))
            )
        comptime if not Self.upper:
            f = -f
        return f.fma(V(self._scale), V(self._threshold))

    def _level(self, h: Float64) -> Float64:
        var z = self._shape * h
        if z > 700:
            if z > 2600:
                return Self._orient(inf[.float64]())
            var excess = (
                _wide_decay(z) * _Wide(self._scale) / _Wide(self._shape)
            )
            return Self._orient(
                (_Wide(Self._orient(self._threshold)) + excess).value()
            )
        if z < -0.5 and Self._orient(self._threshold) < 0:
            if z >= -400 and self._direct_edge():
                return self._bounded[1](z)
            return self._edge(z)
        return self._ordinary[1](h)

    def tail_quantile(
        self, probability: Float64
    ) raises StatisticsError -> Float64:
        """Level for unconditional one-sided mass q in [0,rate].

        Raise invalid_probability outside this interval. At zero return
        the support endpoint, possibly infinite. Overflow gives signed
        infinity. No mutation.
        """
        if not (probability >= 0 and probability <= self._rate):
            raise StatisticsError.invalid_probability
        if probability == self._rate:
            return self._threshold
        if probability == 0:
            return self._limit()
        return self._level(_log_ratio[1](self._rate, probability))

    def return_level(self, period: Float64) raises StatisticsError -> Float64:
        """Level exceeded once per period observations in the fitted law.

        Require period >= 1/rate or raise invalid_probability. Positive
        infinity requests the endpoint. Overflow gives signed infinity.
        """
        var first = 1 / self._rate
        if not period >= first:
            raise StatisticsError.invalid_probability
        if not isfinite(period):
            return self._limit()
        if period == first:
            return self._threshold
        return self._level(log1p(period.fma(self._rate, -1)))

    def return_levels[
        width: Int = 4
    ](self, periods: ImmSpan[Float64, _]) raises StatisticsError -> List[
        Float64
    ]:
        """Return n levels in order with the same checks as return_level.

        O(1+n) time and owned output, O(1) scratch. Empty gives empty.
        Use widths 1, 2, 4 or 8. No partial result on failure.
        """
        _special_width[width]()
        comptime V = SIMD[DType.float64, width]
        var first = 1 / self._rate
        var shifted = Self._orient(self._threshold) < 0 and self._shape < 0
        var direct = shifted and self._direct_edge()
        var levels = List[Float64](length=len(periods), fill=0)
        var i = 0
        while len(periods) - i >= width:
            # The loop guard bounds both the load and store.
            var t = periods.unsafe_ptr().unsafe_load[width=width](i)
            if not t.ge(first).reduce_and():
                raise StatisticsError.invalid_probability
            var h = log1p(t.fma(V(self._rate), V(-1)))
            var z = h * V(self._shape)
            var slow = ~isfinite(t) | z.gt(700)
            if shifted:
                slow |= z.lt(-400.0 if direct else -0.5)
            if slow.reduce_or():
                for j in range(width):
                    levels[i + j] = self.return_level(t[j])
            else:
                var mask = z.lt(-0.5)
                var y: V
                if direct and mask.reduce_and():
                    y = self._bounded[width](z)
                else:
                    y = self._ordinary[width](h)
                    if direct and mask.reduce_or():
                        y = mask.select(self._bounded[width](z), y)
                y = t.eq(first).select(V(self._threshold), y)
                levels.unsafe_ptr().unsafe_store(i, y)
            i += width
        while i < len(periods):
            levels[i] = self.return_level(periods[i])
            i += 1
        return levels^

    def tail_probability(
        self, level: Float64
    ) raises StatisticsError -> Float64:
        """Unconditional one-sided mass beyond level, zero at a finite bound.

        Require level on the modeled side including the cutoff. Reject NaN
        with nonfinite_input and the other side with invalid_rule. Infinity
        on the chosen side gives zero. Does not mutate the model.
        """
        var x = Self._orient(level)
        var u = Self._orient(self._threshold)
        if isnan(x):
            raise StatisticsError.nonfinite_input
        if x < u:
            raise StatisticsError.invalid_rule
        if x == u:
            return self._rate
        if not isfinite(x):
            return 0
        var y = _Wide(x) + _Wide(-u)
        var d = y / _Wide(self._scale)
        var xi = self._shape
        var h: Float64
        if xi == 0:
            h = d.value()
        else:
            var r = d * _Wide(abs(xi))
            var v = r.value()
            if v < 1e-8:
                h = d.value() * (1 + (0.5 if xi < 0 else -0.5) * v)
            elif xi < 0 and v > 0.5:
                var rem = _remainder(self._scale, xi, x, u)
                if rem.fraction <= 0:
                    return 0
                h = _log_wide(rem / _Wide(self._scale)) / xi
            elif not isfinite(v):
                h = _log_wide(r) / xi
            else:
                h = log1p(-v if xi < 0 else v) / xi
        return self._rate * _wide_exp[1](-h)
