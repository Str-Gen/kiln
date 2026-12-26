"""Forward univariate Taylor coefficients over independent Float64 lanes."""

from std.collections import Array, ImmSpan
from std.math import exp as _exp
from std.math import log as _log
from std.math import sqrt as _sqrt
from std.math import sin, cos
from ._differentiation import DifferentiationError, _check_input, _checked


struct TaylorJet[order: Int, width: Int = 1](Copyable, Movable):
    """Coefficients of a function of one perturbation, through order 0..16.

    Each of 1, 2, 4 or 8 lanes holds an independent expansion. Store
    f^(k)(0)/k!. Copies and moves use O(order+1) time and space at fixed
    width. Operations borrow and return fresh values without retained
    references. Fail the whole operation on any nonfinite input or
    result, including one invalid lane. Underflow follows Float64.
    """

    comptime Vector = SIMD[.float64, Self.width]
    comptime Storage = Array[Self.Vector, Self.order + 1]
    var _coeff: Self.Storage

    def __init__(out self, value: Self.Vector) raises DifferentiationError:
        """Create a finite constant with zero higher coefficients in O(order+1).
        """
        comptime assert 0 <= Self.order <= 16, "Taylor order must be in [0,16]"
        _check_input(value)
        self._coeff = Self.Storage(fill=Self.Vector(0))
        self._coeff[0] = value

    @staticmethod
    def seeded(
        value: Self.Vector, direction: Self.Vector
    ) raises DifferentiationError -> Self:
        """Expand value + direction*t in O(order+1). Both inputs must be finite.
        """
        var out = Self(value)
        _check_input(direction)
        comptime if Self.order > 0:
            out._coeff[1] = direction
        return out^

    @staticmethod
    def variable(value: Self.Vector) raises DifferentiationError -> Self:
        """Expand value + t in O(order+1). At order zero retain only value."""
        return Self.seeded(value, Self.Vector(1))

    def value(self) -> Self.Vector:
        """Copy the constant coefficient in O(1)."""
        return self._coeff[0]

    def coefficient(self, k: Int) raises DifferentiationError -> Self.Vector:
        """Copy derivative k divided by k! in O(1). Reject k outside [0,order].
        """
        if k < 0 or k > Self.order:
            raise DifferentiationError.invalid_derivative(k)
        return self._coeff[k]

    def derivative(self, k: Int) raises DifferentiationError -> Self.Vector:
        """Recover derivative k in O(k+1). Reject invalid k or overflow."""
        var a = self.coefficient(k)
        var fact = Int(1)
        for i in range(2, k + 1):
            fact *= i
        return _checked(a * Float64(fact))

    def __add__(self, rhs: Self) raises DifferentiationError -> Self:
        """Add coefficients in O(order+1), rejecting overflow."""
        var out = Self(Self.Vector(0))
        comptime for k in range(Self.order + 1):
            out._coeff[k] = _checked(self._coeff[k] + rhs._coeff[k])
        return out^

    def __sub__(self, rhs: Self) raises DifferentiationError -> Self:
        """Subtract coefficients in O(order+1), rejecting overflow."""
        var out = Self(Self.Vector(0))
        comptime for k in range(Self.order + 1):
            out._coeff[k] = _checked(self._coeff[k] - rhs._coeff[k])
        return out^

    def __neg__(self) -> Self:
        """Negate all coefficients in O(order+1)."""
        var out = self.copy()
        comptime for k in range(Self.order + 1):
            out._coeff[k] = -self._coeff[k]
        return out^

    def __mul__(self, rhs: Self) raises DifferentiationError -> Self:
        """Truncated product in O((order+1)^2), rejecting overflow."""
        var out = Self(Self.Vector(0))
        comptime for k in range(Self.order + 1):
            var c = Self.Vector(0)
            for i in range(k + 1):
                c += self._coeff[i] * rhs._coeff[k - i]
            out._coeff[k] = _checked(c)
        return out^

    def __truediv__(self, rhs: Self) raises DifferentiationError -> Self:
        """Solve rhs * result = self in O((order+1)^2). Require nonzero rhs.value().
        """
        if rhs.value().eq(0).reduce_or():
            raise DifferentiationError.domain_error()
        var out = Self(Self.Vector(0))
        comptime for k in range(Self.order + 1):
            var c = self._coeff[k]
            for i in range(1, k + 1):
                c -= rhs._coeff[i] * out._coeff[k - i]
            out._coeff[k] = _checked(c / rhs.value())
        return out^

    def exp(self) raises DifferentiationError -> Self:
        """Exponential via y' = x'y in O((order+1)^2). Reject overflow."""
        var y = Self(_checked(_exp(self.value())))
        comptime for k in range(1, Self.order + 1):
            var c = Self.Vector(0)
            for i in range(1, k + 1):
                c += Float64(i) * self._coeff[i] * y._coeff[k - i]
            y._coeff[k] = _checked(c / Float64(k))
        return y^

    def log(self) raises DifferentiationError -> Self:
        """Natural log via xy' = x' in O((order+1)^2). Require positive value.
        """
        if self.value().le(0).reduce_or():
            raise DifferentiationError.domain_error()
        var y = Self(_checked(_log(self.value())))
        comptime for k in range(1, Self.order + 1):
            var c = Self.Vector(0)
            for i in range(1, k):
                c += Float64(i) * y._coeff[i] * self._coeff[k - i]
            y._coeff[k] = _checked(
                (self._coeff[k] - c / Float64(k)) / self.value()
            )
        return y^

    def sqrt(self) raises DifferentiationError -> Self:
        """Solve y*y = self in O((order+1)^2). Require strictly positive value.
        """
        if self.value().le(0).reduce_or():
            raise DifferentiationError.domain_error()
        var y = Self(_checked(_sqrt(self.value())))
        comptime for k in range(1, Self.order + 1):
            var c = self._coeff[k]
            for i in range(1, k):
                c -= y._coeff[i] * y._coeff[k - i]
            y._coeff[k] = _checked(c / (2 * y.value()))
        return y^

    def sincos(self) raises DifferentiationError -> Tuple[Self, Self]:
        """Return sine and cosine in radians in O((order+1)^2). Reject overflow.
        """
        var s = Self(_checked(sin(self.value())))
        var c = Self(_checked(cos(self.value())))
        comptime for k in range(1, Self.order + 1):
            var a = Self.Vector(0)
            var b = Self.Vector(0)
            for i in range(1, k + 1):
                var u = Float64(i) * self._coeff[i]
                a += u * c._coeff[k - i]
                b -= u * s._coeff[k - i]
            s._coeff[k] = _checked(a / Float64(k))
            c._coeff[k] = _checked(b / Float64(k))
        return s^, c^


trait JetFunction:
    """A pure expression on independent lanes, including scalar tails."""

    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        ...


def jet_derivatives[
    order: Int, width: Int, F: JetFunction
](points: ImmSpan[Float64, _]) raises DifferentiationError -> List[Float64]:
    """Evaluate the requested derivative at each finite point in order.

    Order zero returns function values. Borrow without mutation. Empty
    input gives an empty list. Evaluate complete groups of 1, 2, 4 or
    8 with scalar tails. For n points use O(n) output, O(order+1)
    scratch plus F, and O(n*(order+1)) work plus F calls. On a
    failed group discard the entire output.
    """
    var out = List[Float64](length=len(points), fill=0)
    var i = 0
    var src = points.unsafe_ptr()
    var dst = out.unsafe_ptr()
    while i <= len(points) - width:
        # SAFETY: the complete group lies inside both disjoint live spans.
        var x = src.unsafe_load[width=width](i)
        var y = F.evaluate(TaylorJet[order, width].variable(x))
        dst.unsafe_store[width=width](i, y.derivative(order))
        i += width
    while i < len(points):
        var y = F.evaluate(TaylorJet[order].variable(points[i]))
        out[i] = y.derivative(order)
        i += 1
    return out^
