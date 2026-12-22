"""Checked distribution functions. See docs/distributions.md."""

from std.math import erfc, exp, isfinite


enum DistributionError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid distribution parameters or query."""

    case invalid_location
    case invalid_scale
    case nonfinite_argument


def _normal_extreme(z: Float64) -> Float64:
    # Called only for 37.5 <= z < 39. Integration by parts gives
    # a remainder bounded by the next term, 135135 / z**14.
    var r = 1 / (z * z)
    var scale = Float64(10395)
    comptime for coefficient in [-945, 105, -15, 3, -1, 1]:
        scale = scale.fma(r, Float64(coefficient))
    scale *= Float64(0.39894228040143267793994606) / z

    # Keep both factors normal until the final product so the result
    # only rounds into the subnormal range once.
    var quarter = -0.25 * z
    var e = quarter * z
    var residual = quarter.fma(z, -e)
    var root = exp(e)
    return (scale.fma(2 * residual, scale) * root) * root


struct NormalDistribution(ImplicitlyCopyable):
    """Normal law with finite location and positive finite standard deviation.

    Construction, copies and queries use constant time and space. No
    allocation or mutation. Use binary64 with gradual underflow.
    """

    var _mean: Float64
    var _scale: Float64

    def __init__(
        out self, mean: Float64 = 0, scale: Float64 = 1
    ) raises DistributionError:
        """Check mean before scale. Defaults to the standard normal."""
        if not isfinite(mean):
            raise DistributionError.invalid_location
        if not isfinite(scale) or scale <= 0:
            raise DistributionError.invalid_scale
        self._mean = mean
        self._scale = scale

    def tails(
        self, x: Float64
    ) raises DistributionError -> Tuple[Float64, Float64]:
        """Return P(X <= x) and P(X > x) for a finite argument.

        Compute the smaller tail directly. It can round to zero while
        its complement is one, including when standardization overflows.
        """
        if not isfinite(x):
            raise DistributionError.nonfinite_argument
        var distance = x - self._mean
        var z: Float64
        if isfinite(distance):
            z = distance / self._scale
        else:
            # Finite operands can overflow subtraction only with opposite
            # signs. Here dividing first cannot cause cancellation.
            z = x / self._scale - self._mean / self._scale
        var small = Float64(0)
        if abs(z) >= 37.5:
            if abs(z) < 39:
                small = _normal_extreme(abs(z))
        else:
            var u = abs(z) * Float64(0.70710678118654752440084436)
            small = erfc(u) * 0.5
        if z < 0:
            return small, 1 - small
        return 1 - small, small

    def cdf(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X <= x), requiring finite x. See tails for rounding."""
        return self.tails(x)[0]

    def survival(self, x: Float64) raises DistributionError -> Float64:
        """Return P(X > x), requiring finite x. See tails for rounding."""
        return self.tails(x)[1]
