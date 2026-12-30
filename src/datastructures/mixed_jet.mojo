"""Second-order forward differentiation. See docs/mixed-jet.md."""

from std.collections import Array
from ._differentiation import DifferentiationError, _check_input, _checked


struct MixedJet[dimension: Int, width: Int = 1](Copyable, Movable):
    """Own a value, gradient and symmetric second derivatives in each lane.

    Support 1 to 16 coordinates and 1, 2, 4 or 8 independent Float64 lanes.
    Store actual derivatives, including diagonal entries without scaling.
    One invalid lane fails the entire operation. Underflow follows Float64.
    For dimension d at fixed width, storage and copying cost O(d²). All
    operations borrow unchanged inputs and return independent values.
    """

    comptime Vector = SIMD[.float64, Self.width]
    comptime Gradient = Array[Self.Vector, Self.dimension]
    # A shift folds to a literal length on Mojo 1.3.0. Floor division
    # would prevent callers from passing a plain Array of that length.
    comptime _size = (Self.dimension * (Self.dimension + 1)) >> 1
    comptime Curvature = Array[Self.Vector, Self._size]
    var _value: Self.Vector
    var _first: Self.Gradient
    var _second: Self.Curvature

    def __init__(out self, value: Self.Vector) raises DifferentiationError:
        """Create a finite constant with zero derivatives in O(d²)."""
        comptime assert (
            1 <= Self.dimension <= 16
        ), "MixedJet dimension must be in [1,16]"
        _check_input(value)
        self._value = value
        self._first = Self.Gradient(fill=Self.Vector(0))
        self._second = Self.Curvature(fill=Self.Vector(0))

    @staticmethod
    def _axis(axis: Int) raises DifferentiationError:
        if axis < 0 or axis >= Self.dimension:
            raise DifferentiationError.invalid_derivative(axis)

    @staticmethod
    def variable(
        value: Self.Vector, axis: Int
    ) raises DifferentiationError -> Self:
        """Seed a finite coordinate in O(d²). Require 0 <= axis < d."""
        Self._axis(axis)
        var x = Self(value)
        x._first[axis] = Self.Vector(1)
        return x^

    @staticmethod
    def seeded(
        value: Self.Vector, gradient: Self.Gradient, curvature: Self.Curvature
    ) raises DifferentiationError -> Self:
        """Seed arbitrary finite derivatives in O(d²) with lower rows packed.

        Supply (i,j) at i*(i+1)//2+j for j<=i. The caller is responsible
        for providing consistent derivatives of a smooth expression.
        """
        var x = Self(value)
        for i in range(Self.dimension):
            _check_input(gradient[i])
            x._first[i] = gradient[i]
        for k in range(Self._size):
            _check_input(curvature[k])
            x._second[k] = curvature[k]
        return x^

    def value(self) -> Self.Vector:
        """Copy the primal in O(1)."""
        return self._value

    def first(self, axis: Int) raises DifferentiationError -> Self.Vector:
        """Copy a partial in O(1). Require 0 <= axis < d."""
        Self._axis(axis)
        return self._first[axis]

    def second(self, i: Int, j: Int) raises DifferentiationError -> Self.Vector:
        """Copy a second partial in O(1). Require both axes in [0,d)."""
        Self._axis(i)
        Self._axis(j)
        var row = max(i, j)
        return self._second[row * (row + 1) // 2 + min(i, j)]

    def gradient(self) -> Self.Gradient:
        """Return a fresh gradient in axis order in O(d) time and space."""
        return self._first.copy()

    def __neg__(self) -> Self:
        """Negate the value and all derivatives in O(d²)."""
        var z = self.copy()
        z._value = -z._value
        for i in range(Self.dimension):
            z._first[i] = -z._first[i]
        for k in range(Self._size):
            z._second[k] = -z._second[k]
        return z^

    @staticmethod
    @inline(.always)
    def _combine[
        subtract: Bool
    ](
        a: Self.Vector, b: Self.Vector
    ) raises DifferentiationError -> Self.Vector:
        comptime if subtract:
            return _checked(a - b)
        else:
            return _checked(a + b)

    def _linear[
        subtract: Bool
    ](self, rhs: Self) raises DifferentiationError -> Self:
        var z = Self(Self._combine[subtract](self._value, rhs._value))
        for i in range(Self.dimension):
            z._first[i] = Self._combine[subtract](self._first[i], rhs._first[i])
        for k in range(Self._size):
            z._second[k] = Self._combine[subtract](
                self._second[k], rhs._second[k]
            )
        return z^

    def __add__(self, rhs: Self) raises DifferentiationError -> Self:
        """Add all fields in O(d²). Reject nonfinite results."""
        return self._linear[False](rhs)

    def __sub__(self, rhs: Self) raises DifferentiationError -> Self:
        """Subtract all fields in O(d²). Reject nonfinite results."""
        return self._linear[True](rhs)
