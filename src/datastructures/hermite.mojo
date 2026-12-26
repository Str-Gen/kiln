"""Physicists' and probabilists' Hermite polynomials."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._binary_scale import _Wide
from .three_term import (
    ThreeTermRecurrence,
    RecurrenceStep,
    _degree,
    _evaluate,
    _many,
)


@fieldwise_init
struct _Hermite(ThreeTermRecurrence):
    var a: Float64

    def coefficients(self, k: Int) -> RecurrenceStep:
        return RecurrenceStep(self.a, 0, self.a * Float64(k - 1), 1)


def _hermite[
    probabilists: Bool, derivative: Int
](n: Int) raises SpecialFunctionError -> Tuple[_Hermite, Int, _Wide]:
    comptime assert 0 <= derivative <= 16, "invalid derivative order"
    _degree(n)
    var a = Float64(1) if probabilists else Float64(2)
    if derivative > n:
        return _Hermite(a), 0, _Wide(0)
    var scale = _Wide(1)
    for k in range(derivative):
        scale = scale * _Wide(a * Float64(n - k))
    return _Hermite(a), n - derivative, scale


def hermite[
    probabilists: Bool = False, derivative: Int = 0
](n: Int, x: Float64) raises SpecialFunctionError -> Float64:
    """Hermite H_n(x), or He_n(x) if probabilists, differentiated 0..16 times.

    Require 0 <= n < 2^31 and finite x. Degree zero gives one,
    derivative above degree gives zero. Report overflow. O(n+1)
    work and O(1) space, no mutation.
    """
    var (b, k, s) = _hermite[probabilists, derivative](n)
    return _evaluate[1](b, k, 0, s, x, 0)


def hermite_many[
    width: Int = 1, probabilists: Bool = False, derivative: Int = 0
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply hermite[probabilists,derivative](n,x) to k borrowed points.

    Validate n even for empty input, which gives empty. Use width 1,
    2, 4 or 8. No mutation or retention. Raise at the first failing
    index. O(1+k(n+1)) work, O(width) scratch and k owned output slots.
    """
    var (b, d, s) = _hermite[probabilists, derivative](n)
    return _many[width](b, d, 0, s, xs)
