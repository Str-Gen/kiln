"""Shared checked scalar and SIMD three-term polynomial evaluation."""

from std.collections import ImmSpan
from std.math import frexp, isfinite, sqrt
from ._binary_scale import _rescale
from ._compensated import _compensated_add
from ._special import SpecialFunctionError, _special_width, _special_blocks


struct RecurrenceStep(ImplicitlyCopyable):
    """Coefficients of ((linear*x+constant)*p - previous*q)/divisor.

    Here p and q are the preceding two polynomial values. A step
    owns four finite scalars and requires a nonzero divisor.
    """

    var linear: Float64
    var constant: Float64
    var previous: Float64
    var divisor: Float64
    var _residual: Float64

    def __init__(
        out self,
        linear: Float64,
        constant: Float64,
        previous: Float64,
        divisor: Float64,
    ):
        """Store the coefficients in constant time without validation."""
        self.linear = linear
        self.constant = constant
        self.previous = previous
        self.divisor = divisor
        self._residual = 0


trait ThreeTermRecurrence:
    """Supply coefficients independently of the evaluation points."""

    def coefficients(self, k: Int) -> RecurrenceStep:
        """Return the coefficients for degree k >= 1 in constant time."""
        ...


trait _EndpointRecurrence(ThreeTermRecurrence):
    """Match the ratio of successive values at a distinguished point."""

    comptime symmetric: Bool

    def refine[w: Int](self, t: SIMD[.float64, w]) -> SIMD[.bool, w]:
        """Select offsets needing endpoint correction."""
        return abs(t).le(0.0009765625 if Self.symmetric else 0.5)

    def endpoint(self, k: Int) -> Tuple[Float64, Float64, Float64]:
        """Return the coefficients a,g,d for the first-difference form."""
        ...


trait _ReflectedRecurrence(Deinitable, _EndpointRecurrence):
    """The negative endpoint uses the same law with reflected parameters."""

    def reflected(self) -> Self:
        ...


@inline(.never)
def _at_endpoint[
    B: _EndpointRecurrence, //, w: Int
](
    b: B,
    n: Int,
    t: SIMD[.float64, w],
    initial: SIMD[.float64, w] = SIMD[.float64, w](1),
) -> SIMD[.float64, w]:
    # Let delta[k] = p[k] - (g[k]/d[k])*p[k-1].
    # Substitution in the original recurrence cancels p[k-2].
    # At t=0 every delta is zero, even when p is small.
    var p = initial
    var delta = SIMD[.float64, w](0)
    var carry = SIMD[.float64, w](0)
    for k in range(1, n + 1):
        var (a, g, d) = b.endpoint(k)
        delta = (t * a).fma(p, Float64(k - 1) * delta) / d
        # A long run of corrections below one ulp must accumulate.
        var ratio = SIMD[.float64, w](g / d)
        var product = p * ratio
        var low = p.fma(ratio, -product) + carry * ratio
        p, carry = _compensated_add[w](product, low, delta)
    return p + carry


def _degree(n: Int) raises SpecialFunctionError:
    if n < 0 or n > 2147483647:
        raise SpecialFunctionError.domain(0)


def _parameter(x: Float64, bound: Float64) raises SpecialFunctionError:
    if not isfinite(x):
        raise SpecialFunctionError.nonfinite_argument(0)
    if x <= bound:
        raise SpecialFunctionError.domain(0)


struct _Wide(ImplicitlyCopyable):
    """Finite value with an independent binary exponent for rare repairs."""

    var fraction: Float64
    var exponent: Int

    def __init__(out self, value: Float64, exponent: Int = 0):
        var f = frexp(value)
        self.fraction = f[0]
        self.exponent = exponent + Int(f[1])

    def value(self) -> Float64:
        return _rescale(self.fraction, self.exponent)

    def __mul__(self, other: Self) -> Self:
        return Self(
            self.fraction * other.fraction, self.exponent + other.exponent
        )

    def __truediv__(self, other: Self) -> Self:
        return Self(
            self.fraction / other.fraction, self.exponent - other.exponent
        )

    def __add__(self, other: Self) -> Self:
        if self.fraction == 0:
            return other
        if other.fraction == 0:
            return self
        var e = max(self.exponent, other.exponent)
        return Self(
            _rescale(self.fraction, self.exponent - e)
            + _rescale(other.fraction, other.exponent - e),
            e,
        )


@inline(.never)
def _repair[
    B: ThreeTermRecurrence
](b: B, n: Int, x: Float64, order: Int, scale: _Wide) -> Float64:
    var q = _Wide(0)
    var p = _Wide(1)
    for k in range(1, n + 1):
        var c = b.coefficients(k)
        var a = x.fma(c.linear, c.constant)
        var t = _Wide(a) if isfinite(a) and abs(a) > 1e-250 else _Wide(
            c.linear
        ) * _Wide(x) + _Wide(c.constant)
        var y = ((t + _Wide(c._residual)) * p + _Wide(-c.previous) * q) / _Wide(
            c.divisor
        )
        q = p
        p = y
    p = p * scale
    if order:
        var rho = _Wide(sqrt((1 - x) * (1 + x)))
        for k in range(1, abs(order) + 1):
            if order > 0:
                p = p * rho * _Wide(Float64(1 - 2 * k))
            else:
                p = p * rho / _Wide(Float64(2 * k))
    return p.value()


def _extreme[
    width: SIMDLength, //
](x: SIMD[.float64, width]) -> SIMD[.bool, width]:
    return (x.ne(0) & abs(x).lt(1e-60)) | abs(x).gt(1e60)


def _evaluate[
    B: ThreeTermRecurrence,
    //,
    w: Int,
    associated: Bool = False,
    watch: Bool = False,
    group: Int = w,
](
    b: B,
    n: Int,
    m: Int,
    scale: _Wide,
    raw: SIMD[.float64, w],
    base: Int,
    fragile: Bool = False,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var finite = isfinite(raw)
    var valid = finite
    comptime if associated:
        valid &= abs(raw).le(1)
    var x = valid.select(raw, V(0))
    var p = V(1)
    var q = V(0)
    var repair = SIMD[.bool, w](fill=fragile)
    comptime if watch:
        repair |= _extreme(x)
    else:
        repair |= x.ne(0) & abs(x).lt(1e-250)
    for k in range(1, n + 1):
        var c = b.coefficients(k)
        var t = x.fma(V(c.linear), V(c.constant)) + c._residual
        var y = t.fma(p, -c.previous * q) / c.divisor
        comptime if watch:
            repair |= _extreme(t) | _extreme(y)
        q = p
        p = y
    comptime if conforms_to(B, _EndpointRecurrence):
        var t = abs(x) - 1 if B.symmetric else x
        var close = b.refine[w](t)
        if close.reduce_or():
            var argument = close.select(t, V(0))
            comptime for pos in range(0, w, group):
                if close.slice[group, offset=pos]().reduce_or():
                    var a = argument.slice[group, offset=pos]()
                    var endpoint: SIMD[.float64, group]
                    comptime if conforms_to(B, _ReflectedRecurrence):
                        var left = x.slice[group, offset=pos]().lt(0)
                        if left.reduce_and():
                            endpoint = _at_endpoint[group](b.reflected(), n, a)
                        else:
                            endpoint = _at_endpoint[group](b, n, a)
                            if left.reduce_or():
                                endpoint = left.select(
                                    _at_endpoint[group](b.reflected(), n, a),
                                    endpoint,
                                )
                    else:
                        endpoint = _at_endpoint[group](b, n, a)
                    comptime if B.symmetric:
                        if n % 2:
                            endpoint = (
                                x.slice[group, offset=pos]()
                                .lt(0)
                                .select(-endpoint, endpoint)
                            )
                    var y = close.slice[group, offset=pos]().select(
                        endpoint, p.slice[group, offset=pos]()
                    )
                    comptime for j in range(group):
                        p[pos + j] = y[j]
    var factor = V(scale.value())
    comptime if associated:
        if m:
            var rho = sqrt((V(1) - x) * (V(1) + x))
            if m > 0:
                for k in range(1, m + 1):
                    factor *= rho * Float64(1 - 2 * k)
            else:
                for k in range(1, 1 - m):
                    factor *= rho / Float64(2 * k)
    var result = p * factor
    repair |= ~isfinite(result)
    comptime if associated:
        if m:
            repair |= abs(factor).lt(1e-250) & abs(x).lt(1)
    if not (valid & ~repair).reduce_and():
        for i in range(w):
            if not finite[i]:
                raise SpecialFunctionError.nonfinite_argument(base + i)
            if not valid[i]:
                raise SpecialFunctionError.domain(base + i)
            if repair[i]:
                result[i] = _repair(b, n, x[i], m, scale)
                if not isfinite(result[i]):
                    raise SpecialFunctionError.overflow(base + i)
    return result


def _many[
    B: ThreeTermRecurrence,
    //,
    width: Int,
    associated: Bool = False,
    watch: Bool = False,
](
    b: B,
    n: Int,
    m: Int,
    scale: _Wide,
    values: ImmSpan[Float64, _],
    fragile: Bool = False,
) raises SpecialFunctionError -> List[Float64]:
    _special_width[width]()
    # Independent points share the scalar coefficients. Keep one
    # dependency chain per lane, with at most 16 points in flight.
    # Refine only the original groups touching a sensitive endpoint.
    comptime unroll = 1 if width == 1 or watch else 2 if width == 8 else 4
    comptime block = unroll * width

    comptime if unroll > 1:
        if len(values) <= width:

            def single(
                x: SIMD[.float64, width], base: Int
            ) raises SpecialFunctionError {b, n, m, scale, fragile} -> SIMD[
                .float64, width
            ]:
                return _evaluate[width, associated, watch](
                    b, n, m, scale, x, base, fragile
                )

            return _special_blocks[width](values, single)

    def apply(
        x: SIMD[.float64, block], base: Int
    ) raises SpecialFunctionError {b, n, m, scale, fragile} -> SIMD[
        .float64, block
    ]:
        return _evaluate[block, associated, watch, width](
            b, n, m, scale, x, base, fragile
        )

    return _special_blocks[block](values, apply)


struct RecurrencePlan(Copyable, Movable, ThreeTermRecurrence):
    """Reusable owned recurrence starting at P[-1]=0, P[0]=1.

    Store one step per degree, in order. Construction and explicit
    copies use O(n+1) time and storage. No input is retained.
    """

    var _steps: List[RecurrenceStep]
    var _fragile: Bool

    def __init__[
        F: ThreeTermRecurrence
    ](out self, n: Int, family: F) raises SpecialFunctionError:
        """Read degrees 1 through n once each. Require 0 <= n < 2^31.

        Reject nonfinite coefficients or zero divisor as domain(k-1).
        Degree zero makes no calls. Degree errors use index zero.
        """
        _degree(n)
        self._steps = List[RecurrenceStep](capacity=n)
        self._fragile = False
        for k in range(1, n + 1):
            var c = family.coefficients(k)
            if not (
                isfinite(c.linear)
                and isfinite(c.constant)
                and isfinite(c.previous)
                and isfinite(c.divisor)
                and c.divisor != 0
            ):
                raise SpecialFunctionError.domain(k - 1)
            self._fragile |= (
                _extreme(c.linear)
                | _extreme(c.constant)
                | _extreme(c.previous)
                | _extreme(c.divisor)
            )
            self._steps.append(c)

    def degree(self) -> Int:
        """Degree of this plan. O(1), no mutation."""
        return len(self._steps)

    def coefficients(self, k: Int) -> RecurrenceStep:
        """Return a copy for 1 <= k <= degree(). O(1), no mutation."""
        return self._steps[k - 1]

    def value(self, x: Float64) raises SpecialFunctionError -> Float64:
        """Evaluate at finite x in O(n+1) work and O(1) space.

        Degree zero gives one. Report overflow for a nonfinite result.
        No mutation. Coefficients and x use binary64 arithmetic.
        """
        return _evaluate[1, watch=True](
            self, self.degree(), 0, _Wide(1), x, 0, self._fragile
        )

    def values[
        width: Int = 1
    ](self, xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[
        Float64
    ]:
        """Borrow points and return owned values in input order.

        No mutation or retention. Empty gives empty. Use width 1,
        2, 4 or 8. Raise at the first failing index. For k inputs,
        O(1+k(n+1)) work, O(width) scratch and k output slots.
        """
        return _many[width, watch=True](
            self, self.degree(), 0, _Wide(1), xs, self._fragile
        )
