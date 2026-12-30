"""Engine-injected draws and deterministic transforms for existing laws."""

from std.collections import ImmSpan
from std.math import isfinite
from std.sys import size_of
from ._binary_scale import _Wide, _mul_div_magnitude
from ._probability import _load_tail
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _law_width,
)
from .continuous_sampling import _normal_pairs, _open_unit
from .gamma_sampling import _draw_exp, _finite_draw
from .location_distributions import CauchyDistribution, LaplaceDistribution
from .positive_distributions import LognormalDistribution, _hazard_at
from ._special import _wide_exp
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler
from .specialized_distributions import _check_mixture
from .tail_sampling import _check_unit
from ._weight_grid import _CumulativeWeights


def _open_quantile(
    law: Some[ContinuousDistribution], u: Float64
) raises DistributionError -> Float64:
    if not (0 < u and u < 1):
        raise DistributionError.invalid_probability
    return _finite_draw(law.quantile_lanes[1, False](u))


def _open_quantiles[
    width: Int
](
    law: Some[ContinuousDistribution], u: ImmSpan[Float64, _]
) raises DistributionError -> List[Float64]:
    # The participating kernels are total on (0,1). Mask rejected
    # arguments before evaluation, then check failures in input order.
    _law_width[width]()
    var out = List[Float64](capacity=len(u))
    comptime if width == 1:
        for p in u:
            out.append(_open_quantile(law, p))
        return out^
    for i in range(0, len(u), width):
        var p = _load_tail[width](u, i)
        var valid = p.gt(0) & p.lt(1)
        var safe = valid.select(p, SIMD[.float64, width](0.5))
        var y = law.quantile_lanes[width, False](safe)
        for j in range(min(width, len(u) - i)):
            if not valid[j]:
                raise DistributionError.invalid_probability
            out.append(_finite_draw(y[j]))
    return out^


struct LaplaceSampler(ImplicitlyCopyable, RandomSampler):
    """Double-exponential draws with owned location and scale.

    Constant storage and transformation work. Expected O(1) independent
    word draws. Only the borrowed engine advances, including on overflow.
    """

    comptime Output = Float64
    var _law: LaplaceDistribution

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location followed by finite positive scale."""
        self._law = LaplaceDistribution(location, scale)

    def from_unit(self, u: Float64) raises DistributionError -> Float64:
        """Invert an open unit coordinate. Report nonfinite output."""
        return _open_quantile(self._law, u)

    def from_exponential(
        self, magnitude: Float64, negative: Bool
    ) raises DistributionError -> Float64:
        """Combine a nonnegative finite unit-rate draw and an independent sign.

        Select the negative deviation when negative is true. Reject
        negative magnitudes with invalid_shape. Check result overflow.
        """
        if not isfinite(magnitude):
            raise DistributionError.nonfinite_argument
        if magnitude < 0:
            raise DistributionError.invalid_shape
        return _finite_draw(
            self._law._place.apply[1](-magnitude if negative else magnitude)
        )

    def from_units[
        width: Int = 1
    ](self, u: ImmSpan[Float64, _]) raises DistributionError -> List[Float64]:
        """Borrow open coordinates and return a new list in input order.

        Width 1, 2, 4 or 8. O(1+n) time and output, O(width) scratch.
        Empty input gives an empty list. Report the first failing input.
        """
        return _open_quantiles[width](self._law, u)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Invert one 52-bit midpoint. Stream rejection can be unbounded."""
        return self.from_unit(_open_unit(engine))


struct CauchySampler(ImplicitlyCopyable, RandomSampler):
    """Cauchy draws with finite median and positive finite scale.

    Own the parameters. O(1) transformation work and storage, expected
    O(1) independent engine words. Only the borrowed engine advances.
    """

    comptime Output = Float64
    var _law: CauchyDistribution

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location followed by finite positive scale."""
        self._law = CauchyDistribution(location, scale)

    def from_unit(self, u: Float64) raises DistributionError -> Float64:
        """Invert an open unit coordinate using the nearer tail.

        Raise invalid_probability for endpoints and result_too_large
        for unrepresentable finite quantiles.
        """
        return _open_quantile(self._law, u)

    def from_normals(
        self, numerator: Float64, denominator: Float64
    ) raises DistributionError -> Float64:
        """Use the ratio of two independent standard normal variates.

        Require finite inputs and nonzero denominator (invalid_scale).
        Report result_too_large on overflow of the translated ratio.
        """
        if not (isfinite(numerator) and isfinite(denominator)):
            raise DistributionError.nonfinite_argument
        if denominator == 0:
            raise DistributionError.invalid_scale
        var a = self._law._place.at
        var b = self._law._place.scale
        var q = _mul_div_magnitude(abs(numerator), b, abs(denominator))
        if isfinite(q):
            return _finite_draw(
                a - q if (numerator < 0) != (denominator < 0) else a + q
            )
        # A large offset of the opposite sign can recover a finite result.
        var ratio = (_Wide(b) * _Wide(numerator)) / _Wide(denominator)
        return _finite_draw((_Wide(a) + ratio).value())

    def from_units[
        width: Int = 1
    ](self, u: ImmSpan[Float64, _]) raises DistributionError -> List[Float64]:
        """Borrow open probabilities and return a fresh list in order.

        Width 1, 2, 4 or 8. O(1+n) time and output, O(width) scratch.
        Empty input gives an empty list. Report the first failing input.
        """
        return _open_quantiles[width](self._law, u)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Invert one 52-bit midpoint. Stream rejection can be unbounded."""
        return self.from_unit(_open_unit(engine))


struct LognormalSampler(ImplicitlyCopyable, RandomSampler):
    """Exponentiate a normal with owned log-location and log-scale.

    Constant storage and transformation work. Expected O(1) words per
    draw or pair. Only the borrowed engine advances. No spare is cached.
    """

    comptime Output = Float64
    var _law: LognormalDistribution

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location and positive finite scale of the logarithm."""
        self._law = LognormalDistribution(location, scale)

    def from_standard(self, z: Float64) raises DistributionError -> Float64:
        """Transform a finite standard normal z to exp(location + scale*z).

        Allow underflow to zero. Raise result_too_large on overflow.
        """
        if not isfinite(z):
            raise DistributionError.nonfinite_argument
        return _draw_exp(z.fma(self._law._sigma, self._law._mu))

    def from_standards[
        width: Int = 1
    ](self, values: ImmSpan[Float64, _]) raises DistributionError -> List[
        Float64
    ]:
        """Borrow finite normal variates and return a fresh list in order.

        Width 1, 2, 4 or 8. O(1+n) time and output, O(width) scratch.
        Empty input gives an empty list. Report the first failing input.
        """
        _law_width[width]()
        comptime V = SIMD[.float64, width]
        var out = List[Float64](capacity=len(values))
        comptime if width == 1:
            for z in values:
                out.append(self.from_standard(z))
            return out^
        for i in range(0, len(values), width):
            var z = _load_tail[width](values, i)
            var finite = isfinite(z)
            var x = finite.select(z, V(0)).fma(
                V(self._law._sigma), V(self._law._mu)
            )
            # Clamp even infinities from the affine map. The two
            # sentinels exponentiate to zero and infinity respectively.
            var y = _wide_exp[width](min(V(710), max(V(-746), x)))
            for j in range(min(width, len(values) - i)):
                if not finite[j]:
                    raise DistributionError.nonfinite_argument
                out.append(_finite_draw(y[j]))
        return out^

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Use only the cosine of one Box–Muller pair, even on overflow."""
        return self.from_standard(_normal_pairs[1](engine)[0])

    def sample_pair[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Tuple[Float64, Float64]:
        """Use both normals in cosine then sine order.

        Same stream consumption as one sample, including on failure.
        Return both results or raise result_too_large if either overflows.
        """
        var a, b = _normal_pairs[1](engine)
        return self.from_standard(a), self.from_standard(b)


@fieldwise_init
struct _PhaseChoice(ImplicitlyCopyable):
    var end: Float64
    var rate: Float64
    var index: Int


struct HyperexponentialSampler(Copyable, Movable, RandomSampler):
    """Choose one exponential phase, then draw its waiting time.

    Own a table of k positive phases in input order. Copies take O(k)
    space and work. No stream state or borrows are retained.
    """

    comptime Output = Float64
    var _phases: List[_PhaseChoice]

    def __init__(
        out self, weights: ImmSpan[Float64, _], rates: ImmSpan[Float64, _]
    ) raises DistributionError:
        """Check nonempty equal lengths and nonnegative finite weights.

        Require a positive weight and finite positive rates, including
        inactive phases. O(n) work and O(k) output for fixed binary64.
        """
        var _, active = _check_mixture(weights, rates)
        if active > Int.max // size_of[_PhaseChoice]():
            raise DistributionError.result_too_large
        self._phases = List[_PhaseChoice](capacity=active)
        var cuts = _CumulativeWeights(weights)
        for i in range(len(weights)):
            if weights[i] > 0:
                self._phases.append(
                    _PhaseChoice(cuts.advance(weights[i]), rates[i], i)
                )

    def _select(self, u: Float64) raises DistributionError -> _PhaseChoice:
        _check_unit(u)
        var lo = 0
        var hi = len(self._phases) - 1
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if u < self._phases[mid].end:
                hi = mid
            else:
                lo = mid + 1
        return self._phases[lo]

    def phase(self, u: Float64) raises DistributionError -> Int:
        """Return the original index for u in [0,1), O(1+log k).

        Choose the first normalized exact prefix strictly above u.
        Invalid coordinates raise invalid_probability. Constant scratch.
        """
        return self._select(u).index

    def from_units(
        self, u: Float64, v: Float64
    ) raises DistributionError -> Float64:
        """Choose by u and invert that phase's CDF at independent v.

        Require both in [0,1). Allow underflow to zero and report
        result_too_large on overflow. O(1+log k) work, O(1) scratch.
        """
        var choice = self._select(u)
        _check_unit(v)
        return _finite_draw(_hazard_at[1, False](v) / choice.rate)

    def sample_with_phase[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Tuple[Int, Float64]:
        """Draw original index and waiting time with two open midpoints.

        Advance only the engine, including on overflow. Expected O(1+log k)
        time, O(1) scratch. Arbitrary engines can reject indefinitely.
        """
        var choice = self._select(_open_unit(engine))
        var v = _open_unit(engine)
        return choice.index, _finite_draw(_hazard_at[1, False](v) / choice.rate)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Use sample_with_phase and return only the waiting time."""
        return self.sample_with_phase(engine)[1]
