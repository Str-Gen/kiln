"""Four laws on nonnegative integers. See docs/count-distributions.md."""

from std.math import isfinite, log, log1p
from ._compensated import _LaneTotals
from ._special import _wide_exp
from .continuous_distribution import (
    DistributionError,
    _check_shape,
    _probabilities,
)
from .count_distribution import CountDistribution
from .incomplete_beta import _Beta, _power, _offset
from .positive_distributions import _hazard_tails


struct BernoulliDistribution(CountDistribution, ImplicitlyCopyable):
    """Indicator of a single success. Own p. O(1) time and storage per query."""

    var _p: Float64

    def __init__(out self, p: Float64) raises DistributionError:
        """Require finite probability in [0,1]."""
        if not isfinite(p) or p < 0 or p > 1:
            raise DistributionError.invalid_probability
        self._p = p

    def support(self) -> Tuple[Int, Optional[Int]]:
        """Use a singleton for a deterministic outcome."""
        return Int(self._p == 1), Optional(Int(self._p > 0))

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        return k.eq(0).select(V(1 - self._p), k.eq(1).select(V(self._p), V(0)))

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        return k.eq(0).select(V(1 - self._p), k.gt(0).cast[.float64]()), k.eq(
            0
        ).select(V(self._p), k.lt(0).cast[.float64]())


def _failures_support(p: Float64) -> Tuple[Int, Optional[Int]]:
    if p == 1:
        return 0, Optional(0)
    return 0, None


struct GeometricDistribution(CountDistribution, ImplicitlyCopyable):
    """Number of failures before one success.

    Own the probability and log failure rate. Mass and tails take O(1)
    work and space. Inverses follow CountDistribution.
    """

    var _p: Float64
    var _rate: Float64

    def __init__(out self, p: Float64) raises DistributionError:
        """Require a finite, positive success probability at most one."""
        if not isfinite(p) or p <= 0 or p > 1:
            raise DistributionError.invalid_probability
        self._p = p
        self._rate = -log1p(-p) if p < 1 else 0

    def support(self) -> Tuple[Int, Optional[Int]]:
        """Failures start at zero and are unbounded unless success is certain.
        """
        return _failures_support(self._p)

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        if self._p == 1:
            return k.eq(0).cast[.float64]()
        var x = max(V(0), k.cast[.float64]())
        return k.ge(0).select(self._p * _wide_exp[w](-self._rate * x), V(0))

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        if self._p == 1:
            return k.ge(0).cast[.float64](), k.lt(0).cast[.float64]()
        var x = max(V(0), k.cast[.float64]() + 1)
        var (a, b) = _hazard_tails[w](self._rate * x)
        return k.eq(0).select(V(self._p), a), k.eq(0).select(V(1 - self._p), b)

    def _inverse[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.int64, w]:
        _probabilities[w](p)
        comptime K = SIMD[.int64, w]
        if self._p == 1:
            return K(0)
        # Narrow groups and laws with at least three quarters of their
        # mass at zero usually finish before a logarithm pays for itself.
        comptime if w < 4:
            return self._search[w, upper](p)
        if self._p >= 0.75:
            return self._search[w, upper](p)
        # A log gives a candidate, but a rounded exact jump can be on
        # either side. Use the same tail predicates as the integer search.
        var position = -(log(p) if upper else log1p(-p)) / self._rate
        if not position.lt(4503599627370496.0).reduce_and():
            return self._search[w, upper](p)
        var k = position.cast[.int64]()
        var (a, b) = self.tail_lanes[w](k)
        var (u, v) = self.tail_lanes[w](k - 1)
        var here = b.le(p) if upper else a.ge(p)
        var before = v.gt(p) if upper else u.lt(p)
        if (here & (before | k.eq(0))).reduce_and():
            return k
        return self._search[w, upper](p)


def _count_offset[
    w: Int, tail: Bool
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    p: SIMD[.float64, w],
    k: SIMD[.int64, w],
) -> SIMD[.float64, w]:
    # The second beta shape is the integer k (mass) or k+1 (CDF).
    # Above 2^53 the rounded b may move a concentrated distribution
    # several counts. Correct the displacement using two exact pieces
    # of k, including when k+1 itself exceeds the signed integer range.
    var d = _offset[w](a, b, p, 1 - p)
    var large = k.ge(1 << 53)
    if large.reduce_or():
        var hi = (k >> 32).cast[.float64]() * 4294967296.0
        var lo = (k & 4294967295).cast[.float64]()
        comptime if tail:
            lo += 1
        var correction = (hi - b) + lo
        d = large.select((-p).fma(correction, d), d)
    return d


struct NegativeBinomialDistribution(CountDistribution, ImplicitlyCopyable):
    """Failures before r successes, generalized to any positive real shape.

    Own the two parameters. Mass has constant cost. Tails use bounded
    incomplete beta iteration with constant storage. Nonconvergence is
    reported as convergence_failure. Inverses follow CountDistribution.
    """

    var _r: Float64
    var _first: GeometricDistribution

    def __init__(
        out self, successes: Float64, p: Float64
    ) raises DistributionError:
        """Check positive finite shape, then success probability in (0,1]."""
        _check_shape(successes)
        self._r = successes
        self._first = GeometricDistribution(p)

    def support(self) -> Tuple[Int, Optional[Int]]:
        """Failures start at zero and are unbounded unless success is certain.
        """
        return self._first.support()

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._r == 1 or self._first._p == 1:
            return self._first.mass_lanes[w](k)
        comptime V = SIMD[.float64, w]
        # At k>0 the mass is p^r (1-p)^k / (k B(r,k)).
        var a = V(self._r)
        var b = max(V(1), k.cast[.float64]())
        var p = V(self._first._p)
        var q = 1 - p
        var power = _power[w](
            a,
            b,
            p,
            q,
            _count_offset[w, False](a, b, p, k),
            _Beta.prepare[w](a, b).scale,
        )
        var value = _wide_exp[w](k.eq(0).select(a * log(p), power - log(b)))
        return k.ge(0).select(min(value, V(1)), V(0))

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        if self._r == 1 or self._first._p == 1:
            return self._first.tail_lanes[w](k)
        comptime V = SIMD[.float64, w]
        var a = V(self._r)
        var b = max(V(1), k.cast[.float64]() + 1)
        var p = V(self._first._p)
        try:
            var parts = _Beta._at[w](
                a,
                b,
                p,
                _count_offset[w, True](a, b, p, k),
                0,
                _Beta.prepare[w](a, b),
            )
            var (lo, hi) = parts.values()
            return k.ge(0).select(lo, V(0)), k.ge(0).select(hi, V(1))
        except:
            raise DistributionError.convergence_failure


struct HypergeometricDistribution(CountDistribution, ImplicitlyCopyable):
    """Count marked items in a uniform sample drawn without replacement.

    Own the population counts. Construction and copies take O(1) time.
    One mass or tail batch scans at most one support per group using
    O(width) temporary values. Inverses follow CountDistribution.
    """

    comptime MAX_POPULATION = 1000000
    """Inclusive limit for the bounded direct recurrence."""

    var _marked: Int
    var _draws: Int
    var _other: Int
    var _start: Int
    var _stop: Int
    var _mode: Int

    def __init__(
        out self, marked: Int, draws: Int, population: Int
    ) raises DistributionError:
        """Require 0 <= marked, draws <= population <= MAX_POPULATION."""
        if (
            population < 0
            or population > Self.MAX_POPULATION
            or marked < 0
            or marked > population
            or draws < 0
            or draws > population
        ):
            raise DistributionError.invalid_trials
        self._marked = marked
        self._draws = draws
        self._other = population - marked - draws
        self._start = max(0, -self._other)
        self._stop = min(marked, draws)
        self._mode = (marked + 1) * (draws + 1) // (population + 2)

    def support(self) -> Tuple[Int, Optional[Int]]:
        """Smallest and largest feasible marked counts, inclusive."""
        return self._start, Optional(self._stop)

    def _values[
        w: Int
    ](self, k: SIMD[.int64, w]) -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var mode = Int64(self._mode)
        # Each weight is relative to the mode. Keep even the smallest
        # representable probabilities well above intermediate underflow.
        var scale = Float64(1e150)
        var point = k.eq(mode).select(V(scale), V(0))
        var left = _LaneTotals[w]()
        var right = _LaneTotals[w]()
        left.add(k.ge(mode).select(V(scale), V(0)))
        right.add(k.lt(mode).select(V(scale), V(0)))
        comptime for up in [False, True]:
            var j = self._mode
            var weight = scale
            var steps = self._stop - j if up else j - self._start
            for _ in range(steps):
                var num: Int
                var den: Int
                comptime if up:
                    num = (self._marked - j) * (self._draws - j)
                    j += 1
                    den = j * (self._other + j)
                else:
                    num = j * (self._other + j)
                    j -= 1
                    den = (self._marked - j) * (self._draws - j)
                if num * 2 >= den:
                    weight = weight.fma(
                        Float64(num - den) / Float64(den), weight
                    )
                else:
                    weight *= Float64(num) / Float64(den)
                if weight < 1e-185:
                    break
                var value = V(weight)
                point = k.eq(Int64(j)).select(value, point)
                var low = k.ge(Int64(j))
                left.add(low.select(value, V(0)))
                right.add(low.select(V(0), value))
        var a = left.sums + left.carry
        var b = right.sums + right.carry
        var total = a + b
        var direct = a.le(b)
        var tail = min(a, b) / total
        return (
            direct.select(tail, 1 - tail),
            direct.select(1 - tail, tail),
            point / total,
        )

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._values[w](k)[2]

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        var (a, b, _) = self._values[w](k)
        return a, b
