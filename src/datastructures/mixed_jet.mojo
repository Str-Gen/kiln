"""Second-order forward differentiation. See docs/mixed-jet.md."""

from std.collections import Array
from std.math import exp as _exp
from std.math import log as _log
from std.math import sqrt as _sqrt
from std.math import sin as _sin
from std.math import cos as _cos
from ._differentiation import DifferentiationError, _check_input, _checked


trait UnarySecondDerivative:
    """Supply a pure twice differentiable primitive for independent lanes.

    Return the value, first and second derivatives in that order. Reject
    inputs outside the differentiable domain. Use the same rule for every
    width. The caller checks all three results for finiteness.
    """

    @staticmethod
    def evaluate[
        width: Int
    ](x: SIMD[.float64, width]) raises DifferentiationError -> Tuple[
        SIMD[.float64, width], SIMD[.float64, width], SIMD[.float64, width]
    ]:
        ...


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

    def __mul__(self, rhs: Self) raises DifferentiationError -> Self:
        """Multiply in O(d²), including both gradient cross terms.

        Reject nonfinite results. Keep the written addition order in
        every lane and store one entry for each symmetric pair.
        """
        var z = Self(_checked(self._value * rhs._value))
        var k = 0
        for i in range(Self.dimension):
            z._first[i] = _checked(
                self._first[i] * rhs._value + self._value * rhs._first[i]
            )
            for j in range(i + 1):
                var h = (
                    self._second[k] * rhs._value + self._value * rhs._second[k]
                )
                h += self._first[i] * rhs._first[j]
                h += self._first[j] * rhs._first[i]
                z._second[k] = _checked(h)
                k += 1
        return z^

    def __truediv__(self, rhs: Self) raises DifferentiationError -> Self:
        """Solve z*rhs = self in O(d²), without forming a reciprocal.

        Reject either signed zero in the denominator with domain_error.
        Reject nonfinite results, including intermediate overflow.
        """
        if rhs._value.eq(0).reduce_or():
            raise DifferentiationError.domain_error()
        var z = Self(_checked(self._value / rhs._value))
        var k = 0
        for i in range(Self.dimension):
            z._first[i] = _checked(
                (self._first[i] - z._value * rhs._first[i]) / rhs._value
            )
            for j in range(i + 1):
                var h = self._second[k] - z._value * rhs._second[k]
                h -= z._first[i] * rhs._first[j]
                h -= z._first[j] * rhs._first[i]
                z._second[k] = _checked(h / rhs._value)
                k += 1
        return z^

    def _chain(
        self, value: Self.Vector, slope: Self.Vector, curvature: Self.Vector
    ) raises DifferentiationError -> Self:
        var z = Self(_checked(value))
        _ = _checked(slope)
        _ = _checked(curvature)
        var k = 0
        for i in range(Self.dimension):
            z._first[i] = _checked(slope * self._first[i])
            var outer = curvature * self._first[i]
            for j in range(i + 1):
                z._second[k] = _checked(
                    slope * self._second[k] + outer * self._first[j]
                )
                k += 1
        return z^

    def compose[
        Rule: UnarySecondDerivative
    ](self) raises DifferentiationError -> Self:
        """Evaluate Rule once and propagate both derivatives in O(d²) extra work.

        Propagate domain errors. Require all returned lanes finite, even
        for a zero direction. Reject nonfinite derivative results.
        """
        var y, s, c = Rule.evaluate(self._value)
        return self._chain(y, s, c)

    def exp(self) raises DifferentiationError -> Self:
        """Compute the exponential in O(d²). Reject overflow."""
        var y = _exp(self._value)
        return self._chain(y, y, y)

    def sin(self) raises DifferentiationError -> Self:
        """Compute sine in radians in O(d²). Reject derivative overflow."""
        var s = _sin(self._value)
        return self._chain(s, _cos(self._value), -s)

    def cos(self) raises DifferentiationError -> Self:
        """Compute cosine in radians in O(d²). Reject derivative overflow."""
        var c = _cos(self._value)
        return self._chain(c, -_sin(self._value), -c)

    def sincos(self) raises DifferentiationError -> Tuple[Self, Self]:
        """Share sine and cosine values in O(d²), with angles in radians."""
        var s = _sin(self._value)
        var c = _cos(self._value)
        return self._chain(s, c, -s), self._chain(c, -s, -c)

    def log(self) raises DifferentiationError -> Self:
        """Natural log in O(d²). Require strictly positive values in every lane.
        """
        if self._value.le(0).reduce_or():
            raise DifferentiationError.domain_error()
        var z = Self(_checked(_log(self._value)))
        var k = 0
        for i in range(Self.dimension):
            z._first[i] = _checked(self._first[i] / self._value)
            for j in range(i + 1):
                # Differentiate x * z_i = x_i without forming 1/x².
                var h = self._second[k] - z._first[i] * self._first[j]
                z._second[k] = _checked(h / self._value)
                k += 1
        return z^

    def sqrt(self) raises DifferentiationError -> Self:
        """Positive square root in O(d²). Require strictly positive input."""
        if self._value.le(0).reduce_or():
            raise DifferentiationError.domain_error()
        var z = Self(_checked(_sqrt(self._value)))
        var twice = 2 * z._value
        var k = 0
        for i in range(Self.dimension):
            z._first[i] = _checked(self._first[i] / twice)
            for j in range(i + 1):
                # Differentiate z² = x and subtract both cross terms.
                var term = z._first[i] * z._first[j]
                z._second[k] = _checked((self._second[k] - term - term) / twice)
                k += 1
        return z^

    def hessian(self) -> Array[Self.Gradient, Self.dimension]:
        """Expand symmetric second derivatives in O(d²) work and owned space."""
        var h = Array[Self.Gradient, Self.dimension](
            fill=Self.Gradient(fill=Self.Vector(0))
        )
        var k = 0
        for i in range(Self.dimension):
            for j in range(i + 1):
                h[i][j] = self._second[k]
                h[j][i] = self._second[k]
                k += 1
        return h^

    def _lane(
        self, index: Int
    ) raises DifferentiationError -> MixedJet[Self.dimension]:
        var outp = MixedJet[Self.dimension](self._value[index])
        for i in range(Self.dimension):
            outp._first[i] = self._first[i][index]
        for k in range(Self._size):
            outp._second[k] = self._second[k][index]
        return outp^
