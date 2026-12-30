"""Fixed-work Monte Carlo integration with an injected word stream."""
from std.math import isfinite
from ._binary_scale import _Wide
from ._exact_products import _Bins, _Factor, _add_product, _magnitude
from .big_integer import BigInt
from .big_rational import _ratio_to_float64, _sqrt_ratio_to_float64
from .continuous_sampling import _open_unit
from .quadrature import QuadratureError, _from_edge
from .random_engines import RandomWordEngine
from .summation_condition import _Digits, _accumulate, _integer


@fieldwise_init
struct MonteCarloEstimate(ImplicitlyCopyable):
    """Owned volume-scaled mean, estimated standard error and call count.

    The uncertainty assumes independent uniform points and finite
    variance. It is not a deterministic error bound.
    """

    var value: Float64
    var standard_error: Float64
    var evaluations: Int


def _estimate(
    mut sum: _Digits, mut squares: _Bins, volume: _Wide, count: Int
) raises QuadratureError -> MonteCarloEstimate:
    # Sum and sum of squares are integer multiples of 2^-1074 and
    # 2^-2148. Subtract the potentially close moments before rounding.
    var negative, high = _magnitude(sum)
    var _, top = _magnitude(squares)
    var s = _integer(sum, 0, high)
    var q = _integer(squares, 0, top)
    var n = BigInt(count)
    var delta = n * q - s * s
    var factor = _Factor(volume.fraction)
    var m = BigInt.from_unsigned(factor.mantissa)
    var power = volume.exponent + factor.shift - 2148
    var value = _ratio_to_float64(s * m, n, power)
    var error = Float64(0)
    if delta:
        var a = delta * (m * m)
        var b = n * n * BigInt(count - 1)
        error = _sqrt_ratio_to_float64(a, b, power)
    if not isfinite(value) or not isfinite(error):
        raise QuadratureError.arithmetic_failure
    return MonteCarloEstimate(-value if negative else value, error, count)


def monte_carlo_box[
    d: Int, E: RandomWordEngine
](
    f: Some[def(Array[Float64, d]) -> Float64],
    lower: Array[Float64, d],
    upper: Array[Float64, d],
    mut engine: E,
    *,
    samples: Int,
) raises QuadratureError -> MonteCarloEstimate:
    """Estimate a finite d-dimensional box integral and its standard error.

    Require d>0 and samples>=2. Check each finite lower <= upper
    before drawing. A zero width returns zero with no evaluations.
    Each sample consumes one open midpoint per axis in index order
    before calling f. Retain neither callback, bounds nor stream.
    Rounding can reach endpoints. First nonfinite sample or final
    overflow raises without rolling back calls or stream advancement.

    For fixed binary64 and Int, O(d) scratch and O(samples*d)
    expected time plus callbacks. Arbitrary streams can reject
    indefinitely. See docs/alternative-quadrature.md.
    """
    comptime assert d > 0, "box dimension must be positive"
    comptime assert d <= Int.max // 4096, "box exponent range exceeds Int"
    if samples < 2:
        raise QuadratureError.invalid_budget
    var volume = _Wide(1)
    for i in range(d):
        var a = lower[i]
        var b = upper[i]
        if not (isfinite(a) and isfinite(b)):
            raise QuadratureError.nonfinite_input
        if b < a:
            raise QuadratureError.invalid_scale
        var width = b - a
        if isfinite(width):
            volume = volume * _Wide(width)
        else:
            volume = volume * _Wide(b * 0.5 - a * 0.5, 1)
    if volume.fraction == 0:
        return MonteCarloEstimate(0, 0, 0)
    var sum = _Digits(fill=0)
    var squares = _Bins(fill=0)
    var point = Array[Float64, d](fill=0)
    for _ in range(samples):
        for j in range(d):
            var u = _open_unit(engine)
            if u <= 0.5:
                point[j] = _from_edge(lower[j], upper[j], u)
            else:
                point[j] = _from_edge(upper[j], lower[j], 1 - u)
        var y = f(point)
        if not isfinite(y):
            raise QuadratureError.nonfinite_evaluation
        var v = _Factor(y)
        _ = _accumulate(sum, v)
        _add_product(squares, v, v, 1)
    return _estimate(sum, squares, volume, samples)
