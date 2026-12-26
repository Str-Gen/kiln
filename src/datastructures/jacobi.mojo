"""Real Jacobi polynomials with two independent endpoint parameters."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._binary_scale import _Wide
from .three_term import (
    _ReflectedRecurrence,
    RecurrenceStep,
    _degree,
    _evaluate,
    _many,
    _parameter,
)


@fieldwise_init
struct _Jacobi(_ReflectedRecurrence):
    var alpha: Float64
    var beta: Float64

    comptime symmetric = True

    def reflected(self) -> Self:
        return Self(self.beta, self.alpha)

    def refine[w: Int](self, t: SIMD[.float64, w]) -> SIMD[.bool, w]:
        if max(self.alpha, self.beta) > 1e100:
            return t.eq(0)
        return abs(t).le(0.0009765625)

    def coefficients(self, k: Int) -> RecurrenceStep:
        var a = self.alpha
        var b = self.beta
        var j = Float64(k)
        if k == 1:
            return RecurrenceStep(
                (a + 1) * 0.5 + (b + 1) * 0.5, (a - b) * 0.5, 0, 1
            )
        # Keep the small positive terms when both shapes approach −1.
        var u = (a + 1) + Float64(k - 2)
        var v = (b + 1) + Float64(k - 2)
        if max(a, b) > 1e100:
            # Divide through before forming cubic products. In this
            # range 2k is below one ulp of the larger shape.
            var half = a * 0.5 + b * 0.5
            var previous = (min(u, v) / j) * (0.5 * max(u, v) / half)
            return RecurrenceStep(half / j, ((a - b) * 0.5) / j, previous, 1)
        var z = u + v
        var h = (a + 1) + (b + 1) + Float64(k - 2)
        return RecurrenceStep(
            (z + 1) * (z + 2) * z,
            (z + 1) * (a - b) * (a + b),
            2 * u * v * (z + 2),
            (2 * j) * h * z,
        )

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        # At x=1 the successive ratio is (k+alpha)/k.
        # Scale the difference equation so its previous coefficient
        # is k−1 as required by the shared endpoint kernel.
        var a = self.alpha
        var b = self.beta
        var j = Float64(k)
        if k == 1:
            return (a + 1) * 0.5 + (b + 1) * 0.5, a + 1, 1
        if max(a, b) > 1e100:
            # Only t=0 selects this path for extreme shapes.
            return 0, a + j, j
        var u = (a + 1) + Float64(k - 2)
        var v = (b + 1) + Float64(k - 2)
        var z = u + v
        var h = (a + 1) + (b + 1) + Float64(k - 2)
        var factor = (h / v) * (z / (z + 2))
        return (z + 1) * z / (2 * v), (u + 1) * factor, j * factor


def _jacobi[
    derivative: Int
](n: Int, a: Float64, b: Float64) raises SpecialFunctionError -> Tuple[
    _Jacobi, Int, _Wide
]:
    comptime assert 0 <= derivative <= 16, "invalid derivative order"
    _degree(n)
    _parameter(a, -1)
    _parameter(b, -1)
    if derivative > n:
        return _Jacobi(a, b), 0, _Wide(0)
    var scale = _Wide(1)
    for j in range(derivative):
        var factor = (a + 1) * 0.5 + (b + 1) * 0.5 + Float64(n + j - 1) * 0.5
        scale = scale * _Wide(factor)
    return (
        _Jacobi(a + Float64(derivative), b + Float64(derivative)),
        n - derivative,
        scale,
    )


def jacobi[
    derivative: Int = 0
](
    n: Int, alpha: Float64, beta: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate the indicated derivative of the Jacobi polynomial.

    Normalize P_n(1) to the generalized binomial (n+alpha choose n).
    Require 0 <= n < 2^31, finite alpha and beta > −1, finite x,
    and derivative 0..16. P_0 = 1. Derivatives above n give zero.
    Raise on overflow. O(n+1) work, O(1) scratch and no mutation.
    """
    var (family, d, scale) = _jacobi[derivative](n, alpha, beta)
    return _evaluate[1](family, d, 0, scale, x, 0)


def jacobi_many[
    width: Int = 1, derivative: Int = 0
](
    n: Int, alpha: Float64, beta: Float64, xs: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply jacobi[derivative] to k borrowed points in order.

    Validate n and both parameters even for empty input, which gives
    an empty list. Use width 1, 2, 4 or 8. Raise at the first failing
    point. O(1+k(n+1)) work, O(width) scratch and k owned slots.
    No mutation or retained reference.
    """
    var (family, d, scale) = _jacobi[derivative](n, alpha, beta)
    return _many[width](family, d, 0, scale, xs)
