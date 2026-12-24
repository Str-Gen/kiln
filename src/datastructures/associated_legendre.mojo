"""Legendre polynomials of signed integer order on the unit interval."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._binary_scale import _Wide
from .three_term import (
    _EndpointRecurrence,
    RecurrenceStep,
    _degree,
    _evaluate,
    _many,
)


@fieldwise_init
struct _Legendre(_EndpointRecurrence):
    var m: Int

    comptime symmetric = True

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        var j = abs(self.m) + k
        var g = Float64(k + 2 * abs(self.m))
        return Float64(2 * j - 1), g, Float64(j - self.m)

    def coefficients(self, k: Int) -> RecurrenceStep:
        var j = abs(self.m) + k
        return RecurrenceStep(
            Float64(2 * j - 1), 0, Float64(j + self.m - 1), Float64(j - self.m)
        )


def _start(n: Int, m: Int) raises SpecialFunctionError -> Int:
    _degree(n)
    if m < -n or m > n:
        raise SpecialFunctionError.domain(0)
    return n - abs(m)


def legendre_p(
    n: Int, m: Int, x: Float64
) raises SpecialFunctionError -> Float64:
    """Associated Legendre P_n^m(x) including the Condon–Shortley phase.

    Require 0 <= n < 2^31, |m| <= n and finite |x| <= 1. Negative
    order uses the factorial ratio convention. Degree zero gives one.
    Raise on overflow. O(n+1) work, O(1) space and no mutation.
    """
    var count = _start(n, m)
    return _evaluate[1, True](_Legendre(m), count, m, _Wide(1), x, 0)


def legendre_p(n: Int, x: Float64) raises SpecialFunctionError -> Float64:
    """As legendre_p(n,0,x) with ordinary Legendre normalization."""
    return legendre_p(n, 0, x)


def legendre_p_many[
    width: Int = 1
](n: Int, m: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Evaluate legendre_p(n,m,x) at k borrowed points in order.

    Validate n and m even when empty. Empty returns an empty list.
    Use width 1, 2, 4 or 8. Raise at the first failing index. No
    mutation or retention. O(1+k(n+1)) work, O(width) scratch and
    k owned output slots.
    """
    var count = _start(n, m)
    return _many[width, True](_Legendre(m), count, m, _Wide(1), xs)


def legendre_p_many[
    width: Int = 1
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """As legendre_p_many[width](n,0,xs), including empty input."""
    return legendre_p_many[width](n, 0, xs)
