"""Chebyshev bases and owned first-kind series on finite intervals."""

from std.collections import ImmSpan
from std.math import abs, isfinite
from ._special import SpecialFunctionError, _special_blocks, _special_width
from ._binary_scale import _Wide
from .three_term import (
    _degree,
    _EndpointRecurrence,
    _evaluate,
    _many,
    RecurrenceStep,
)


@fieldwise_init
struct _Chebyshev[second: Bool](_EndpointRecurrence):
    comptime symmetric = True

    def refine[w: Int](self, t: SIMD[.float64, w]) -> SIMD[.bool, w]:
        # At |x|=1 the original recurrence works entirely in exact
        # small integers. Keep it even in a mixed group.
        return t.ne(0) & abs(t).le(0.0009765625)

    def coefficients(self, k: Int) -> RecurrenceStep:
        if k == 1 and not Self.second:
            return RecurrenceStep(1, 0, 0, 1)
        return RecurrenceStep(2, 0, 1, 1)

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        comptime if Self.second:
            return Float64(2 * k), Float64(k + 1), Float64(k)
        else:
            if k == 1:
                return 1, 1, 1
            var d = Float64(k - 1)
            return 2 * d, d, d


def chebyshev_t(n: Int, x: Float64) raises SpecialFunctionError -> Float64:
    """Return T_n(x), with T_0 = 1. No mutation.

    Require finite x and 0 <= n < 2^31. Allow extrapolation and
    raise on overflow. O(n+1) time and O(1) space.
    """
    _degree(n)
    return _evaluate[1](_Chebyshev[False](), n, 0, _Wide(1), x, 0)


def chebyshev_u(n: Int, x: Float64) raises SpecialFunctionError -> Float64:
    """Return U_n(x), with U_0 = 1. Same bounds and errors as chebyshev_t."""
    _degree(n)
    return _evaluate[1](_Chebyshev[True](), n, 0, _Wide(1), x, 0)


def chebyshev_t_prime(
    n: Int, x: Float64
) raises SpecialFunctionError -> Float64:
    """Return T_n'(x) = n U_(n−1)(x), zero for n=0.

    Same preconditions, errors, bounds and purity as chebyshev_t.
    """
    _degree(n)
    return _evaluate[1](
        _Chebyshev[True](), max(n - 1, 0), 0, _Wide(Float64(n)), x, 0
    )


def chebyshev_t_many[
    width: Int = 1
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Evaluate T_n at k borrowed points in order. Return k owned values.

    Validate n even for empty input, which gives an empty list.
    Use width 1, 2, 4 or 8. Report the first failing point with
    chebyshev_t semantics. No mutation or retained reference.
    O(1+k(n+1)) work and O(width) scratch.
    """
    _degree(n)
    return _many[width](_Chebyshev[False](), n, 0, _Wide(1), xs)


def chebyshev_u_many[
    width: Int = 1
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """As chebyshev_t_many for U_n, including validation on empty spans."""
    _degree(n)
    return _many[width](_Chebyshev[True](), n, 0, _Wide(1), xs)


def chebyshev_t_prime_many[
    width: Int = 1
](n: Int, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """As chebyshev_t_many for the derivative of T_n. Degree zero gives zeros.
    """
    _degree(n)
    return _many[width](
        _Chebyshev[True](), max(n - 1, 0), 0, _Wide(Float64(n)), xs
    )


struct _Window(ImplicitlyCopyable):
    var lo: Float64
    var hi: Float64
    var factor: Float64
    var length: Float64
    var total: Float64
    var residual: Float64

    def __init__(out self, a: Float64, b: Float64) raises SpecialFunctionError:
        if not isfinite(a) or not isfinite(b):
            raise SpecialFunctionError.nonfinite_argument(0)
        if not a < b:
            raise SpecialFunctionError.domain(0)
        self.lo = a
        self.hi = b
        # Leave headroom for 2x, b−a and a+b. Keep tiny intervals
        # unscaled and retain the low part of a+b at the midpoint.
        self.factor = (
            0.25 if max(abs(a), abs(b)) > Float64.max_finite / 4 else 1
        )
        var left = a * self.factor
        var right = b * self.factor
        self.length = right - left
        self.total = left + right
        var r = self.total - left
        self.residual = (left - (self.total - r)) + (right - r)

    def span(self) -> _Wide:
        return _Wide(self.length) / _Wide(self.factor)

    def coordinate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        var y = x * self.factor
        return (((y + y) - self.total) - self.residual) / self.length

    def distance[
        w: Int
    ](self, x: SIMD[.float64, w], sign: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var end = sign.lt(0).select(V(self.lo), V(self.hi))
        var d = (x - end) * self.factor
        return (d + d) / self.length


@inline(.always)
def _clenshaw[
    w: Int, endpoint: Bool
](a: ImmSpan[Float64, _], t: SIMD[.float64, w], s: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # Require at least one coefficient. Reinsch's difference
    # d_j = b_j - s b_(j+1) avoids subtracting adjacent large
    # partial sums near an endpoint s. There t is the offset from s.
    comptime V = SIMD[.float64, w]
    var b = V(0)
    var d = V(0)
    var twice = t + t
    for j in range(len(a) - 1, 0, -1):
        var c = V(a[j])
        comptime if endpoint:
            d = twice.fma(b, s.fma(d, c))
            b = s.fma(b, d)
        else:
            var y = twice.fma(b, c - d)
            d = b
            b = y
    var first = V(0.5 * a[0])
    comptime if endpoint:
        return t.fma(b, s.fma(d, first))
    else:
        return t.fma(b, first - d)


@inline(.never)
def _repair_clenshaw(c: ImmSpan[Float64, _], t: Float64, s: Float64) -> Float64:
    var d = _Wide(0)
    var b = _Wide(0)
    var twice = _Wide(2 * t)
    for j in range(len(c) - 1, 0, -1):
        if s != 0:
            d = twice * b + (_Wide(s) * d + _Wide(c[j]))
            b = _Wide(s) * b + d
        else:
            var y = twice * b + (_Wide(c[j]) + _Wide(-1) * d)
            d = b
            b = y
    var sign = _Wide(s if s != 0 else -1)
    return (_Wide(t) * b + (_Wide(c[0], -1) + sign * d)).value()


struct ChebyshevSeries(Copyable, Movable):
    """Own c_0/2 + sum_(j>0) c_j T_j on a closed interval.

    Use the affine coordinate taking lower to −1 and upper to 1.
    An empty series represents zero. An independent copy costs
    O(n+1) time and space for n coefficients. Moves cost O(1).
    """

    var _c: List[Float64]
    var _interval: _Window
    var _small: Bool

    def __init__(
        out self,
        coefficients: ImmSpan[Float64, _],
        lower: Float64 = -1,
        upper: Float64 = 1,
    ) raises SpecialFunctionError:
        """Copy finite coefficients after checking finite lower < upper.

        Accept an empty span. Report the first nonfinite coefficient.
        No mutation or retained reference. O(n+1) time and space.
        """
        self._interval = _Window(lower, upper)
        self._c = List[Float64](capacity=len(coefficients))
        self._small = False
        for i in range(len(coefficients)):
            var c = coefficients[i]
            if not isfinite(c):
                raise SpecialFunctionError.nonfinite_argument(i)
            self._small |= c != 0 and abs(c) < 1e-250
            self._c.append(c)

    def __init__(
        out self, interval: _Window, var computed: List[Float64]
    ) raises SpecialFunctionError:
        # A transform or derivative already owns these coefficients.
        self._interval = interval
        self._small = False
        for i in range(len(computed)):
            var c = computed[i]
            if not isfinite(c):
                raise SpecialFunctionError.overflow(i)
            self._small |= c != 0 and abs(c) < 1e-250
        self._c = computed^

    def coefficients(self) -> ImmSpan[Float64, origin_of(self._c[0])]:
        """Borrow all coefficients in O(1), empty on zero-length input.

        Keep this series alive and unchanged for the borrow.
        """
        return ImmSpan(self._c)

    def lower(self) -> Float64:
        """Read the inclusive lower endpoint in O(1), even for zero."""
        return self._interval.lo

    def upper(self) -> Float64:
        """Read the inclusive upper endpoint in O(1), even for zero."""
        return self._interval.hi

    def _block[
        w: Int
    ](
        self, raw: SIMD[.float64, w], base: Int
    ) raises SpecialFunctionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var valid = (
            isfinite(raw)
            & raw.ge(self._interval.lo)
            & raw.le(self._interval.hi)
        )
        var x = valid.select(raw, V(self._interval.lo))
        var t = self._interval.coordinate[w](x)
        var y = V(0)
        var close = abs(t).ge(0.75)
        var sign = t.lt(0).select(V(-1), V(1))
        var dist = V(0)
        if len(self._c):
            if not close.reduce_and():
                y = _clenshaw[w, False](self._c, t, sign)
            if close.reduce_or():
                dist = self._interval.distance[w](x, sign)
                var end = _clenshaw[w, True](self._c, dist, sign)
                y = close.select(end, y)
        if self._small or not (valid & isfinite(y)).reduce_and():
            for j in range(w):
                if not isfinite(raw[j]):
                    raise SpecialFunctionError.nonfinite_argument(base + j)
                if not valid[j]:
                    raise SpecialFunctionError.domain(base + j)
                if self._small or not isfinite(y[j]):
                    y[j] = _repair_clenshaw(
                        self._c,
                        dist[j] if close[j] else t[j],
                        sign[j] if close[j] else 0,
                    )
                    if not isfinite(y[j]):
                        raise SpecialFunctionError.overflow(base + j)
        return y

    def value(self, x: Float64) raises SpecialFunctionError -> Float64:
        """Evaluate at a finite point of the closed interval.

        Return zero for empty coefficients, raise on overflow. No
        mutation. O(n+1) time and O(1) scratch.
        """
        return self._block[1](x, 0)

    def values[
        width: Int = 1
    ](self, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
        Float64
    ]:
        """Return value at k borrowed points in order. Report first error.

        Use width 1, 2, 4 or 8. Empty input gives an empty list.
        O(1+k(n+1)) work, O(width) scratch and k owned slots.
        No mutation or retained reference.
        """
        _special_width[width]()
        comptime block = 1 if width == 1 else min(16, 4 * width)

        def apply(
            x: SIMD[.float64, block], base: Int
        ) raises SpecialFunctionError {self} -> SIMD[.float64, block]:
            return self._block[block](x, base)

        return _special_blocks[block](xs, apply)

    def derivative(self) raises SpecialFunctionError -> Self:
        """Own the derivative series with respect to the original x.

        An empty or constant series gives an empty derivative. Raise
        overflow at the first unrepresentable output index. No mutation.
        O(n+1) work and output space, O(1) scratch besides the output.
        """
        var count = max(0, len(self._c) - 1)
        var result = List[Float64](length=count, fill=0)
        var factor = _Wide(4) / self._interval.span()
        # T'_j = j U_(j−1). Each preceding coefficient of opposite
        # parity gets the same contribution with the halved c_0 rule.
        for parity in range(2):
            var total = _Wide(0)
            for i in range(count - 1 - parity, -1, -2):
                total = total + _Wide(self._c[i + 1]) * _Wide(Float64(i + 1))
                result[i] = (total * factor).value()
        return Self(self._interval, result^)

    def integral(self) raises SpecialFunctionError -> Float64:
        """Integrate over the whole interval. Empty gives zero.

        No mutation. O(n+1) work, O(1) space. Raise on overflow.
        """
        if not len(self._c):
            return 0
        var total = _Wide(self._c[0], -1)
        for i in range(2, len(self._c), 2):
            var k = Float64(i)
            total = total + _Wide(-self._c[i]) / _Wide((k - 1) * (k + 1))
        var result = (total * self._interval.span()).value()
        if not isfinite(result):
            raise SpecialFunctionError.overflow(0)
        return result
