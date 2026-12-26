"""Normalized cardinal sine, its derivative and the radians convention."""

from std.collections import ImmSpan
from std.math import isfinite, pi
from ._pi_reduce import (
    _sinc_series,
    _prime_series,
    _pi_part,
    _half_cell,
    _cardinal,
    _radian_ratio,
)
from ._special import _four_way, SpecialFunctionError, _special_values


def _group[
    w: Int, radians: Bool, prime: Bool
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    # A complete central SIMD group needs one series and no
    # reduction modulo pi. The ordered comparison also tests finiteness.
    comptime if not radians and w > 1:
        if abs(x).le(0.25).reduce_and():
            var z = abs(x).lt(1e-18).select(SIMD[.float64, w](0), x) * Float64(
                pi
            )
            comptime if prime:
                return x * _four_way[12, _prime_series(), w](z * z)
            else:
                return _four_way[12, _sinc_series(), w](z * z)
    var valid = isfinite(x)
    if not valid.reduce_and():
        for j in range(w):
            if not valid[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
    comptime if radians or w == 1:
        if abs(x).le(3e-9).reduce_and():
            comptime if prime:
                return x * Float64(-3.28986813369645287294)
            else:
                return SIMD[.float64, w](1)
    comptime if radians:
        return _radian_ratio[w](x)
    else:
        var (r, sign) = _pi_part[w](x)
        var (s, c, ratio) = _half_cell[w](r)
        return _cardinal[w, prime](x, sign * s / Float64(pi), sign * c, ratio)


def sinc(x: Float64) raises SpecialFunctionError -> Float64:
    """Normalized sin(pi*x)/(pi*x), continued at zero by one.

    Require finite x. Exact zero at nonzero integer inputs. Bounded
    work and space, no mutation.
    """
    return _group[1, False, False](x, 0)


def sinc_derivative(x: Float64) raises SpecialFunctionError -> Float64:
    """Derivative of normalized sinc at finite x. Zero at the origin.

    At nonzero integer n return (-1)^n/n. Bounded work and space,
    no mutation.
    """
    return _group[1, False, True](x, 0)


def sinc_radians(x: Float64) raises SpecialFunctionError -> Float64:
    """Unnormalized sin(x)/x for finite x, continued at zero by one.

    Bounded work and space, no mutation. A tiny result may underflow.
    """
    return _group[1, True, False](x, 0)


def sinc_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply normalized sinc in order with width 1, 2, 4 or 8.

    Borrow without mutation or retention. Empty gives an empty list.
    Return owned output or fail at the first nonfinite index. O(n+1)
    work and output space, O(width) temporary values.
    """
    return _special_values[width](values, _group[width, False, False])


def sinc_derivative_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply sinc_derivative with the same batch contract, costs and
    first-error rule as sinc_many. Empty gives an empty list.
    """
    return _special_values[width](values, _group[width, False, True])


def sinc_radians_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply sinc_radians with the same batch contract, costs and
    first-error rule as sinc_many. Empty gives an empty list.
    """
    return _special_values[width](values, _group[width, True, False])
