"""Custom cylinder solutions and their first x derivatives."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._wave_core import _Cylinder


trait BesselCombination:
    """A fixed linear combination of two independent cylinder solutions.

    With modified=False use J and Y in that order. With True use
    I and K. The method is called once per scalar or batch call.
    """

    comptime modified: Bool

    def weights(self) -> Tuple[Float64, Float64]:
        """Return finite coefficients, constant with respect to x."""
        ...


def cylinder[
    P: BesselCombination, //, derivative: Bool = False
](v: Float64, x: Float64, policy: P) raises SpecialFunctionError -> Float64:
    """Evaluate the combination or its first derivative at x > 0.

    Require finite data and abs(v) <= 1024. Reject failed convergence,
    zero as a pole and overflow. Constant storage, O(1+abs(v)) work
    plus one call to weights.
    """
    var (a, b) = policy.weights()
    return _Cylinder[P.modified](v, a, b, derivative=derivative).evaluate[1](
        x, 0
    )


def cylinder_many[
    P: BesselCombination, //, width: Int = 1, derivative: Bool = False
](
    v: Float64, x: ImmSpan[Float64, _], policy: P
) raises SpecialFunctionError -> List[Float64]:
    """Map cylinder over a borrowed span. Validate all shared parameters first.

    Empty gives an empty owned list. Report the first failing index.
    Width is 1, 2, 4 or 8. O(1+n) output, O(width) scratch and
    O(1+n*(1+abs(v))) work plus one call to weights.
    """
    var (a, b) = policy.weights()
    return _Cylinder[P.modified](v, a, b, derivative=derivative).many[width](x)


def cyl_bessel_j_prime(
    v: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """First x derivative of J of real order v at x.

    Require finite inputs and abs(v) <= 1024. See the real branch below.
    Negative x requires integral order. At zero use the finite
    right-hand limit if it exists, raising pole otherwise.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[False](v, 1, 0, derivative=True, first=True).evaluate[1](
        x, 0
    )


def cyl_bessel_j_prime_many[
    width: Int = 1
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_bessel_j_prime to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[False](v, 1, 0, derivative=True, first=True).many[width](x)


def cyl_neumann_prime(
    v: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """First x derivative of Y of real order v at x.

    Require finite inputs and abs(v) <= 1024. Require x > 0.
    Zero is a pole. Negative arguments are outside the domain.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[False](v, 0, 1, derivative=True).evaluate[1](x, 0)


def cyl_neumann_prime_many[
    width: Int = 1
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_neumann_prime to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[False](v, 0, 1, derivative=True).many[width](x)


def cyl_bessel_i_prime(
    v: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """First x derivative of I of real order v at x.

    Require finite inputs and abs(v) <= 1024. See the real branch below.
    Negative x requires integral order. At zero use the finite
    right-hand limit if it exists, raising pole otherwise.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[True](v, 1, 0, derivative=True, first=True).evaluate[1](
        x, 0
    )


def cyl_bessel_i_prime_many[
    width: Int = 1
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_bessel_i_prime to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[True](v, 1, 0, derivative=True, first=True).many[width](x)


def cyl_bessel_k_prime(
    v: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """First x derivative of K of real order v at x.

    Require finite inputs and abs(v) <= 1024. Require x > 0.
    Zero is a pole. Negative arguments are outside the domain.
    Reject overflow or failed convergence. O(1+abs(v)) work and
    constant storage for fixed precision.
    """
    return _Cylinder[True](v, 0, 1, derivative=True).evaluate[1](x, 0)


def cyl_bessel_k_prime_many[
    width: Int = 1
](v: Float64, x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
    Float64
]:
    """Apply cyl_bessel_k_prime to a borrowed span. Return an independent list.

    Check order even on empty input, which gives an empty result.
    Report the first failing index. Width is 1, 2, 4 or 8. O(1+n)
    output, O(width) scratch and O(1+n*(1+abs(v))) work.
    """
    return _Cylinder[True](v, 0, 1, derivative=True).many[width](x)
