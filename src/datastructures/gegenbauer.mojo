"""Gegenbauer (ultraspherical) polynomials with a real shape parameter."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._binary_scale import _Wide
from .three_term import (
    _EndpointRecurrence,
    RecurrenceStep,
    _degree,
    _evaluate,
    _many,
    _parameter,
)


@fieldwise_init
struct _Gegenbauer(_EndpointRecurrence):
    var shape: Float64

    comptime symmetric = True

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        var h = Float64(k - 1)
        return 2 * (h + self.shape), h + 2 * self.shape, Float64(k)

    def coefficients(self, k: Int) -> RecurrenceStep:
        # Halve every coefficient so 2*shape need not fit.
        return RecurrenceStep(
            self.shape + Float64(k - 1),
            0,
            self.shape + Float64(k - 2) / 2,
            Float64(k) / 2,
        )


def _gegenbauer[
    derivative: Int
](n: Int, lam: Float64) raises SpecialFunctionError -> Tuple[
    _Gegenbauer, Int, _Wide
]:
    comptime assert 0 <= derivative <= 16, "invalid derivative order"
    _degree(n)
    _parameter(lam, -0.5)
    if derivative > n or (lam == 0 and n > 0):
        return _Gegenbauer(lam), 0, _Wide(0)
    var scale = _Wide(1)
    for k in range(derivative):
        scale = scale * _Wide(2) * _Wide(lam + Float64(k))
    return _Gegenbauer(lam + Float64(derivative)), n - derivative, scale


def gegenbauer[
    derivative: Int = 0
](n: Int, lam: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Gegenbauer C_n^(lam)(x) differentiated 0..16 times.

    Require 0 <= n < 2^31, finite lam > -1/2 and finite x.
    Degree zero gives one. Derivative above degree or positive
    degree with lam=0 gives zero. Report overflow. O(n+1) work
    and O(1) storage, no mutation.
    """
    var (b, k, s) = _gegenbauer[derivative](n, lam)
    return _evaluate[1](b, k, 0, s, x, 0, lam != 0 and abs(lam) < 1e-250)


def gegenbauer_many[
    width: Int = 1, derivative: Int = 0
](
    n: Int, lam: Float64, xs: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply gegenbauer[derivative](n,lam,x) to k borrowed points.

    Validate shape and degree even for empty input, which gives empty.
    Use width 1, 2, 4 or 8. No mutation or retention. Raise at the
    first failing index. O(1+k(n+1)) work, O(width) scratch and k
    owned output slots.
    """
    var (b, d, s) = _gegenbauer[derivative](n, lam)
    return _many[width](b, d, 0, s, xs, lam != 0 and abs(lam) < 1e-250)
