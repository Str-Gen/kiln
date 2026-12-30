"""Engine-injected draws and deterministic transforms for existing laws."""

from std.collections import ImmSpan
from std.math import isfinite
from ._binary_scale import _Wide, _mul_div_magnitude
from ._probability import _load_tail
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _law_width,
)
from .continuous_sampling import _open_unit
from .gamma_sampling import _finite_draw
from .location_distributions import CauchyDistribution, LaplaceDistribution
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler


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
