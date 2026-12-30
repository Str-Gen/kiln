"""Stream-ordered draws for Student, Weibull, passage times and maxima."""
from std.math import abs, isfinite, log, log1p, sqrt
from .continuous_distribution import (
    DistributionError,
    _check_scale,
    _check_shape,
)
from .continuous_sampling import _normal_pairs, _open_unit, _unit_uniform
from .gamma_sampling import ChiSquaredSampler, _draw_exp, _finite_draw
from .location_distributions import _Location
from .random_engines import RandomWordEngine
from .random_sampler import RandomSampler


def _check_unit(u: Float64) raises DistributionError:
    if not (u >= 0 and u < 1):
        raise DistributionError.invalid_probability


struct StudentsTSampler(ImplicitlyCopyable, RandomSampler):
    """Student's t as an independent normal divided by a random scale.

    Own the parameters. Expected constant work and constant storage.
    Only the caller's independent uniform engine advances.
    """

    comptime Output = Float64
    var _df: Float64
    var _denominator: ChiSquaredSampler

    def __init__(out self, df: Float64) raises DistributionError:
        """Check positive finite degrees with a representable positive half."""
        self._denominator = ChiSquaredSampler(df)
        self._df = df

    def _logged(
        self, z: Float64, log_chi: Float64
    ) raises DistributionError -> Float64:
        if z == 0:
            return z
        var x = _draw_exp(log(abs(z)) + 0.5 * (log(self._df) - log_chi))
        return -x if z < 0 else x

    def from_standard(
        self, z: Float64, chi_square: Float64
    ) raises DistributionError -> Float64:
        """Combine a finite standard normal and a positive finite chi square.

        Return z times sqrt(df/chi_square). Raise on result overflow.
        Compute in log space if the ratio is outside normal range.
        """
        if not isfinite(z):
            raise DistributionError.nonfinite_argument
        _check_scale(chi_square)
        var v = chi_square / self._df
        if not isfinite(v) or v < 1e-300:
            return self._logged(z, log(chi_square))
        return _finite_draw(z / sqrt(v))

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Draw the normal first. The denominator can fail rejection."""
        var z = _normal_pairs[1](engine)[0]
        return self._scale_draw(z, engine)

    def _scale_draw[
        E: RandomWordEngine
    ](self, z: Float64, mut engine: E) raises DistributionError -> Float64:
        if self._df < 0.25:
            # At such small degrees the denominator may round to zero
            # while the t statistic is still representable.
            return self._logged(z, self._denominator.sample_log(engine))
        return self.from_standard(z, self._denominator.sample(engine))


struct WeibullSampler(ImplicitlyCopyable, RandomSampler):
    """Weibull lifetimes with finite positive shape and scale.

    Own the parameters. O(1) work and space except engine draws.
    Zero is attainable. Report overflow and allow underflow to zero.
    """

    comptime Output = Float64
    var _shape: Float64
    var _scale: Float64
    var _log_scale: Float64

    def __init__(
        out self, shape: Float64, scale: Float64 = 1
    ) raises DistributionError:
        """Validate shape then scale, caching the scale logarithm."""
        _check_shape(shape)
        _check_scale(scale)
        self._shape = shape
        self._scale = scale
        self._log_scale = log(scale)

    def from_unit(self, u: Float64) raises DistributionError -> Float64:
        """Map [0,1) by the inverse cumulative hazard."""
        _check_unit(u)
        if u == 0:
            return 0
        var h = -log1p(-u)
        if self._shape == 1:
            return _finite_draw(self._scale * h)
        if self._shape == 0.5:
            # Apply the scale first. Squaring a tiny hazard on its own
            # can lose a representable lifetime to underflow.
            return _finite_draw((self._scale * h) * h)
        if self._shape == 2:
            return _finite_draw(self._scale * sqrt(h))
        return _draw_exp(self._log_scale + log(h) / self._shape)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Consume one 53-bit unit from the borrowed engine."""
        return self.from_unit(_unit_uniform(engine))


struct InverseGaussianSampler(ImplicitlyCopyable, RandomSampler):
    """Inverse Gaussian first-passage times with positive mean and scale.

    Own the mean and two square roots. O(1) work and storage except
    sourcing uniform bits. The selected result may round to zero.
    """

    comptime Output = Float64
    var _mean: Float64
    var _root: Float64
    var _spread: Float64

    def __init__(
        out self, mean: Float64 = 1, scale: Float64 = 1
    ) raises DistributionError:
        """Check a finite positive mean and then a finite positive scale."""
        if not isfinite(mean) or mean <= 0:
            raise DistributionError.invalid_location
        _check_scale(scale)
        self._mean = mean
        self._root = sqrt(mean)
        self._spread = sqrt(scale)

    def from_standard(
        self, z: Float64, u: Float64
    ) raises DistributionError -> Float64:
        """Select between the two roots using a finite normal and u in [0,1).

        Compare against mean/(mean+smaller) without forming the sum.
        Equality chooses the larger root. Report overflow of the result.
        """
        if not isfinite(z):
            raise DistributionError.nonfinite_argument
        _check_unit(u)
        var a = abs(z) * self._root
        var b = 2 * self._spread
        var ratio: Float64
        var smaller: Float64
        if a <= b:
            # Divide the smaller root by the mean. Rationalize the
            # subtraction to avoid cancellation for separated roots.
            var t = a / b
            var r = 1 / (sqrt(1 + t * t) + t)
            ratio = r * r
            smaller = self._mean * ratio
        else:
            # Here s <= 1 even if the initial product rounded to
            # infinity. Keep the smaller root independent of ratio
            # since just the latter can underflow to zero.
            var s = b / a
            var divisor = sqrt(1 + s * s) + 1
            var r = s / divisor
            ratio = r * r
            var v = (self._spread / abs(z)) * (2 / divisor)
            smaller = v * v
        if u < 1 / (1 + ratio):
            return smaller
        return _finite_draw(self._mean / ratio)

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Consume one normal pair and a separate uniform, in that order."""
        var z = _normal_pairs[1](engine)[0]
        return self.from_standard(z, _unit_uniform(engine))


struct ExtremeValueSampler(ImplicitlyCopyable, RandomSampler):
    """Type I extreme-value draws for maxima, also called the Gumbel law.

    Store a finite location and positive scale. O(1) time and storage
    apart from drawing uniform bits. No retained stream state.
    """

    comptime Output = Float64
    var _place: _Location

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check finite location followed by finite positive scale."""
        self._place = _Location(location, scale)

    def from_unit(self, u: Float64) raises DistributionError -> Float64:
        """Transform u strictly between zero and one. Raise on overflow."""
        if not (u > 0 and u < 1):
            raise DistributionError.invalid_probability
        return _finite_draw(self._place.apply[1](-log(-log(u))))

    def sample[
        E: RandomWordEngine
    ](self, mut engine: E) raises DistributionError -> Float64:
        """Use a 52-bit midpoint to exclude both infinite endpoints."""
        return self.from_unit(_open_unit(engine))
