"""Compensated positive-stream summaries. See docs/positive-means.md."""

from std.collections import ImmSpan
from std.math import exp, isfinite, log, frexp, ldexp
from ._compensated import _compensated_add


enum PositiveMeanError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid stream operation. Failed updates preserve the receiver."""

    case empty
    case sample
    case count
    case weight
    case length


def _scale(var x: Float64, var e: Int) -> Float64:
    # Each ldexp construction uses a representable normal power of two.
    while e < -1022:
        x = ldexp(x, Int32(-512))
        e += 512
    while e > 1023:
        x = ldexp(x, Int32(512))
        e -= 512
    return ldexp(x, Int32(e))


@inline(.always)
def _ordinary[w: Int, //](x: SIMD[.float64, w]) -> Bool:
    # Products and ratios of two admitted values stay in 2^±128.
    comptime lo = ldexp(Float64(1), Int32(-64))
    comptime hi = ldexp(Float64(1), Int32(64))
    return (x.ge(lo) & x.le(hi)).reduce_and()


struct _Sum(ImplicitlyCopyable):
    var power: Int
    var total: Float64
    var error: Float64

    def __init__(out self):
        self.power = Int.min
        self.total = 0
        self.error = 0

    def add(mut self, var x: Float64, power: Int):
        if self.power == Int.min:
            self.power = power
        elif power > self.power:
            self.total = _scale(self.total, self.power - power)
            self.error = _scale(self.error, self.power - power)
            self.power = power
        elif power < self.power:
            x = _scale(x, power - self.power)
        self.total, self.error = _compensated_add[1](self.total, self.error, x)

    def value(self) -> Float64:
        return self.total + self.error


comptime GeometricMean = _Positive[True]
comptime HarmonicMean = _Positive[False]


struct _Positive[geometric: Bool](ImplicitlyCopyable):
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
        var result: Float64
        comptime if Self.geometric:
            result = exp(self._terms.value() / Float64(self._n))
        else:
            result = _scale(
                Float64(self._n) / self._terms.value(), -self._terms.power
            )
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
        self._terms.add(other._terms.total, other._terms.power)
        self._terms.add(other._terms.error, other._terms.power)
        self._n += other._n
        self._low = min(self._low, other._low)
        self._high = max(self._high, other._high)

    def _record(mut self, x: Float64, term: Float64, power: Int):
        self._terms.add(term, power)
        self._low = min(self._low, x)
        self._high = max(self._high, x)
        self._n += 1

    def add(mut self, x: Float64) raises PositiveMeanError:
        """Append one finite positive sample in O(1), checking count."""
        if not isfinite(x) or x <= 0:
            raise PositiveMeanError.sample
        if self._n == Int.max:
            raise PositiveMeanError.count
        comptime if Self.geometric:
            self._record(x, log(x), 0)
        else:
            var parts = frexp(x)
            self._record(x, 1 / parts[0], -Int(parts[1]))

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
            comptime if Self.geometric:
                var terms = log(a)
                comptime for j in range(width):
                    result._record(a[j], terms[j], 0)
            else:
                if _ordinary(a):
                    var reciprocals = 1 / a
                    comptime for j in range(width):
                        result._record(a[j], reciprocals[j], 0)
                else:
                    var parts = frexp(a)
                    var terms = 1 / parts[0]
                    comptime for j in range(width):
                        result._record(a[j], terms[j], -Int(parts[1][j]))
            i += width
        while i < len(x):
            result.add(x[i])
            i += 1
        self = result


comptime WeightedGeometricMean = _Weighted[True]
comptime WeightedHarmonicMean = _Weighted[False]


struct _Weighted[geometric: Bool](ImplicitlyCopyable):
    """Independent constant-size summary over nonnegative weights."""

    var _raw: _Positive[Self.geometric]
    var _mass: _Sum

    def __init__(out self):
        """Start empty in O(1)."""
        self._raw = _Positive[Self.geometric]()
        self._mass = _Sum()

    def count(self) -> Int:
        """Return the number of positive-weight observations in O(1)."""
        return self._raw.count()

    def value(self) raises PositiveMeanError -> Float64:
        """Return the weighted mean in O(1), raising empty at zero mass."""
        if self.count() == 0:
            raise PositiveMeanError.empty
        if self._raw._low == self._raw._high:
            return self._raw._low
        var result: Float64
        comptime if Self.geometric:
            result = exp(self._raw._terms.value() / self._mass.value())
        else:
            result = _scale(
                self._mass.value() / self._raw._terms.value(),
                self._mass.power - self._raw._terms.power,
            )
        return min(self._raw._high, max(self._raw._low, result))

    def merge(mut self, other: Self) raises PositiveMeanError:
        """Combine in O(1). Reject count overflow before changing either sum."""
        if other.count() == 0:
            return
        self._raw.merge(other._raw)
        self._mass.add(other._mass.total, other._mass.power)
        self._mass.add(other._mass.error, other._mass.power)

    def _block[
        w: Int
    ](
        mut self, x: SIMD[.float64, w], weights: SIMD[.float64, w]
    ) raises PositiveMeanError:
        if not (
            isfinite(x) & x.gt(0) & isfinite(weights) & weights.ge(0)
        ).reduce_and():
            for j in range(w):
                if not isfinite(x[j]) or x[j] <= 0:
                    raise PositiveMeanError.sample
                if not isfinite(weights[j]) or weights[j] < 0:
                    raise PositiveMeanError.weight
        if (
            _ordinary(weights)
            and (Self.geometric or _ordinary(x))
            and self.count() <= Int.max - w
        ):
            # At this scale no decomposition is needed. A positive
            # full block also needs only one count-capacity check.
            var values: SIMD[.float64, w]
            comptime if Self.geometric:
                values = weights * log(x)
            else:
                values = weights / x
            comptime for j in range(w):
                self._mass.add(weights[j], 0)
                self._raw._record(x[j], values[j], 0)
            return
        var parts = frexp(weights)
        var terms: SIMD[.float64, w]
        var powers = parts[1]
        comptime if Self.geometric:
            terms = parts[0] * log(x)
        else:
            var sample = frexp(x)
            terms = parts[0] / sample[0]
            powers -= sample[1]
        comptime for j in range(w):
            if weights[j] != 0:
                if self.count() == Int.max:
                    raise PositiveMeanError.count
                var power = Int(parts[1][j])
                self._mass.add(parts[0][j], power)
                self._raw._record(x[j], terms[j], Int(powers[j]))

    def add(mut self, x: Float64, weight: Float64) raises PositiveMeanError:
        """Check finite x>0 and finite weight>=0 in O(1). Ignore zero mass."""
        self._block[1](x, weight)

    def add_all[
        width: Int = 4
    ](
        mut self, x: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises PositiveMeanError:
        """Atomically append n borrowed pairs in O(n+1) time, O(width) scratch.

        Require equal lengths and the scalar domain. Empty does nothing.
        Choose width 1, 2, 4, 8 or 16. Reject count overflow.
        """
        comptime assert width in (1, 2, 4, 8, 16), "invalid mean width"
        if len(x) != len(weights):
            raise PositiveMeanError.length
        var result = self
        var i = 0
        while len(x) - i >= width:
            # Equal lengths and a complete register left in each span.
            result._block[width](
                x.unsafe_ptr().unsafe_load[width=width](i),
                weights.unsafe_ptr().unsafe_load[width=width](i),
            )
            i += width
        while i < len(x):
            result.add(x[i], weights[i])
            i += 1
        self = result
