"""Ordinary and generalized Laguerre polynomials at real arguments."""

from std.collections import ImmSpan
from ._compensated import _compensated_add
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
struct _Laguerre(_EndpointRecurrence):
    var alpha: Float64
    var shift: Int

    comptime symmetric = False

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        return -1.0, self.alpha + Float64(k + self.shift), Float64(k)

    def coefficients(self, k: Int) -> RecurrenceStep:
        # Keep the low part of alpha + 2k-1. For example L_1(a,a)
        # is one even when adding one to a rounds back to a.
        var (b, r) = _compensated_add[1](
            self.alpha, 0, Float64(2 * k - 1 + self.shift)
        )
        var c = RecurrenceStep(
            -1, b, self.alpha + Float64(k - 1 + self.shift), Float64(k)
        )
        c._residual = r
        return c


def _laguerre[
    derivative: Int
](n: Int, alpha: Float64) raises SpecialFunctionError -> Tuple[
    _Laguerre, Int, _Wide
]:
    comptime assert 0 <= derivative <= 16, "invalid derivative order"
    _degree(n)
    _parameter(alpha, -1)
    if derivative > n:
        return _Laguerre(alpha, 0), 0, _Wide(0)
    return (
        _Laguerre(alpha, derivative),
        n - derivative,
        _Wide(Float64(-1 if derivative % 2 else 1)),
    )


def laguerre[
    derivative: Int = 0
](n: Int, alpha: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Generalized Laguerre L_n^(alpha)(x) or its derivative of order 0..16.

    Require 0 <= n < 2^31, finite alpha > -1 and finite x. Degree
    zero gives one, derivative above degree gives zero. Report overflow.
    O(n+1) work and O(1) space, no mutation.
    """
    var (b, k, s) = _laguerre[derivative](n, alpha)
    return _evaluate[1](b, k, 0, s, x, 0)


def laguerre[
    derivative: Int = 0
](n: Int, x: Float64) raises SpecialFunctionError -> Float64:
    """As laguerre[derivative](n,0,x) for ordinary polynomials."""
    return laguerre[derivative](n, 0, x)


def laguerre_many[
    width: Int = 1, derivative: Int = 0
](
    n: Int, alpha: Float64, xs: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply laguerre[derivative](n,alpha,x) to k borrowed points.

    Validate shape and degree even for empty input, which gives empty.
    Use width 1, 2, 4 or 8. No mutation or retention. Raise at the
    first failing index. O(1+k(n+1)) work, O(width) scratch and k
    owned output slots.
    """
    var (b, d, s) = _laguerre[derivative](n, alpha)
    return _many[width](b, d, 0, s, xs)


def laguerre_many[
    width: Int = 1, derivative: Int = 0
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """As laguerre_many[width,derivative](n,0,xs), including empty input."""
    return laguerre_many[width, derivative](n, 0, xs)
