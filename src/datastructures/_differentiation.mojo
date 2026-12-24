"""Shared validation for independent automatic differentiation lanes."""
from std.math import isfinite


union DifferentiationError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid AD input, operation, tape index or derivative order."""

    case invalid_derivative(Int)
    case invalid_node(Int)
    case invalid_shape()
    case nonfinite_input()
    case domain_error()
    case nonfinite_result()


@inline(.always)
def _check_input[
    width: Int
](x: SIMD[.float64, width]) raises DifferentiationError:
    comptime assert width in (
        1,
        2,
        4,
        8,
    ), "differentiation width must be 1, 2, 4 or 8"
    if not isfinite(x).reduce_and():
        raise DifferentiationError.nonfinite_input()


@inline(.always)
def _checked[
    width: Int
](x: SIMD[.float64, width]) raises DifferentiationError -> SIMD[
    .float64, width
]:
    if not isfinite(x).reduce_and():
        raise DifferentiationError.nonfinite_result()
    return x
