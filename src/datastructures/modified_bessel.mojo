"""Modified real-order cylinder functions with optional scaling."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._wave_core import _Cylinder


def cyl_bessel_i[
    scaled: Bool = False
](v: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate I of real order v at x.

    Require finite inputs and abs(v) <= 1024. See the real branch below.
    Negative x requires integral order. At zero use the finite
    right-hand limit if it exists, raising pole otherwise.
    With scaled=True multiply by exp(-abs(x)) before rounding.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[True](v, 1, 0, scaled=scaled, first=True).evaluate[1](x, 0)


def cyl_bessel_i_many[
    width: Int = 1, scaled: Bool = False
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_bessel_i to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[True](v, 1, 0, scaled=scaled, first=True).many[width](x)


def cyl_bessel_k[
    scaled: Bool = False
](v: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate K of real order v at x.

    Require finite inputs and abs(v) <= 1024. Require x > 0.
    Zero is a pole. Negative arguments are outside the domain.
    With scaled=True multiply by exp(x) before rounding.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[True](v, 0, 1, scaled=scaled, second_scale=True).evaluate[
        1
    ](x, 0)


def cyl_bessel_k_many[
    width: Int = 1, scaled: Bool = False
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_bessel_k to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[True](v, 0, 1, scaled=scaled, second_scale=True).many[
        width
    ](x)
