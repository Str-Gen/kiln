"""Piecewise quintic and septic Hermite interpolation on nonuniform knots."""
from std.collections import Array, ImmSpan
from std.math import isfinite
from std.sys import simd_width_of
from .bounds import upper_bound
from .interpolation import (
    InterpolationError,
    _check_domain,
    _observations,
    _abscissas,
    _Weight,
    _ScaledSum,
    _restore_scale,
)


def _factorial(n: Int) -> Int:
    var f = 1
    for i in range(2, n + 1):
        f *= i
    return f


def _numerator[
    order: Int, term: Int, derivative: Int
]() -> Array[Int, order + 1]:
    """Integer coefficients after removing the far-end zero and term!."""
    var p = Array[Int, order + 1](fill=0)
    p[term] = 1
    for i in range(1, order - term + 1):
        p[term + i] = (p[term + i - 1] * (order + i)) // i
    for step in range(derivative):
        # d/dt of (1-t)^a P is (1-t)^(a-1) ((1-t)P' - aP).
        var a = order + 1 - step
        for i in range(order):
            p[i] = (i + 1) * p[i + 1] - (i + a) * p[i]
        p[order] *= -(order + a)
    return p^


@inline(.always)
def _core[
    width: SIMDLength, //, order: Int, term: Int, derivative: Int, skip: Int
](t: SIMD[.float64, width]) -> SIMD[.float64, width]:
    """Horner evaluation after removing skip leading zero coefficients."""
    comptime p = _numerator[order, term, derivative]()
    comptime for i in range(skip):
        comptime assert p[i] == 0, "missing Hermite endpoint zero"
    comptime V = SIMD[.float64, width]
    comptime lead = Float64(p[order])
    var a = V(lead)
    comptime for j in range(order - skip):
        comptime coeff = Float64(p[order - j - 1])
        a = a.fma(t, V(coeff))
    return a


@inline(.always)
def _basis[
    width: SIMDLength, //, order: Int, term: Int, derivative: Int
](t: SIMD[.float64, width], u: SIMD[.float64, width]) -> SIMD[.float64, width]:
    var a = _core[order, term, derivative, max(0, term - derivative)](t)
    comptime for _ in range(order + 1 - derivative):
        a *= u
    return a / Float64(_factorial(term))


@inline(.always)
def _read[
    width: SIMDLength
](data: List[Float64], index: SIMD[.int, width]) -> SIMD[.float64, width]:
    comptime if width == 1:
        return data[index[0]]
    else:
        # SAFETY: every lane is a validated segment endpoint.
        return data.unsafe_ptr().unsafe_gather[width=width](index)


@inline(.always)
def _constant_term[
    width: SIMDLength, //, order: Int, d: Int
](
    a: SIMD[.float64, width],
    b: SIMD[.float64, width],
    t: SIMD[.float64, width],
    u: SIMD[.float64, width],
    h: SIMD[.float64, width],
) -> SIMD[.float64, width]:
    comptime V = SIMD[.float64, width]
    comptime if d == 0:
        # Evaluate the smaller of the two weights. The partition of
        # unity keeps constant observations exact even at large scale.
        var left = t.le(u)
        var near = left.select(a, b)
        var other = left.select(b, a)
        var w = _basis[order, 0, 0](left.select(u, t), left.select(t, u))
        var diff = other - near
        return isfinite(diff).select(
            w.fma(diff, near), (1 - w) * near + w * other
        )
    else:
        # The two basis derivatives sum to zero. A difference avoids
        # amplifying any common vertical offset on short intervals.
        var diff = a - b
        var limited = ~isfinite(diff)
        var result = limited.select(a * 0.5 - b * 0.5, diff)
        comptime for _ in range(d):
            result /= h
        result *= _basis[order, 0, d](t, u)
        return limited.select(result * 2, result)


def _add_term[
    k: Int, j: Int, d: Int
](
    mut acc: _ScaledSum,
    datum: Float64,
    da: Float64,
    db: Float64,
    h: Float64,
    adjustment: Int = 0,
):
    # For j<d the derivative vanishes to order k+1-d at the
    # near endpoint too. Factor every such zero before scaling.
    if datum == 0:
        return
    comptime r = k + 1 - d
    comptime s = j - d if j >= d else r
    var c = _core[k, j, d, s](da / h) / Float64(_factorial(j))
    if c == 0:
        return
    var weight = _Weight(0.5, 1).multiply(abs(datum)).multiply(abs(c))
    comptime for _ in range(s):
        weight = weight.multiply(da).divide(h)
    comptime for _ in range(r):
        weight = weight.multiply(db).divide(h)
    comptime for _ in range(max(j - d, 0)):
        weight = weight.multiply(h)
    comptime for _ in range(max(d - j, 0)):
        weight = weight.divide(h)
    var sign = Float64(-1) if (datum < 0) != (c < 0) else Float64(1)
    acc.add(sign * weight.fraction, weight.exponent + adjustment)


struct HermiteSpline[order: Int](Copyable, Movable, Sized):
    """Owned endpoint data for interpolation through order 2 or 3.

    Use QuinticHermite with two derivatives per knot, SepticHermite
    with three. Require finite values and derivatives in physical
    coordinates. Copy and construction cost O(n) work and space.
    Queries are read-only and retain no borrows. No extrapolation.
    """

    comptime Rows = Array[List[Float64], Self.order + 1]
    var _x: List[Float64]
    var _rows: Self.Rows
    var _tiny: Bool

    def __init__(
        out self,
        x: ImmSpan[Float64, _],
        y: ImmSpan[Float64, _],
        dy: ImmSpan[Float64, _],
        d2y: ImmSpan[Float64, _],
    ) raises InterpolationError where Self.order == 2:
        """Copy equal-length spans with n >= 2. Aliasing is permitted.

        Require strictly increasing finite knots with finite spacings.
        Validate shape, axis, values, then derivatives in order.
        """
        var n = len(x)
        if n < 2 or len(y) != n or len(dy) != n or len(d2y) != n:
            raise InterpolationError.invalid_shape
        self._x = _abscissas(x)
        self._rows = Self.Rows(fill=List[Float64]())
        self._tiny = False
        self._rows[0] = _observations(y, self._tiny)
        self._rows[1] = _observations(dy, self._tiny)
        self._rows[2] = _observations(d2y, self._tiny)

    def __init__(
        out self,
        x: ImmSpan[Float64, _],
        y: ImmSpan[Float64, _],
        dy: ImmSpan[Float64, _],
        d2y: ImmSpan[Float64, _],
        d3y: ImmSpan[Float64, _],
    ) raises InterpolationError where Self.order == 3:
        """As for quintic data, also copying the third derivative at each knot.
        """
        var n = len(x)
        if (
            n < 2
            or len(y) != n
            or len(dy) != n
            or len(d2y) != n
            or len(d3y) != n
        ):
            raise InterpolationError.invalid_shape
        self._x = _abscissas(x)
        self._rows = Self.Rows(fill=List[Float64]())
        self._tiny = False
        self._rows[0] = _observations(y, self._tiny)
        self._rows[1] = _observations(dy, self._tiny)
        self._rows[2] = _observations(d2y, self._tiny)
        self._rows[3] = _observations(d3y, self._tiny)

    def __len__(self) -> Int:
        """Return the number of knots in O(1)."""
        return len(self._x)

    @inline(.never)
    def _scaled[
        d: Int
    ](self, q: Float64, i: Int) raises InterpolationError -> Float64:
        # Keep factors normalized until the sum is complete. Endpoints
        # are handled earlier, so both distances are strictly positive.
        comptime k = Self.order
        var da = q - self._x[i]
        var db = self._x[i + 1] - q
        var h = self._x[i + 1] - self._x[i]
        var a = self._rows[0][i]
        var b = self._rows[0][i + 1]
        var acc = _ScaledSum()
        comptime if d == 0:
            # H0(left)+H0(right)=1. Use the nearer ordinate as anchor.
            if da < db:
                a, b = b, a
                da, db = db, da
            if b != 0:
                var base = _Weight(0.5, 1).multiply(abs(b))
                acc.add(
                    -base.fraction if b < 0 else base.fraction, base.exponent
                )
        var diff = a - b
        if isfinite(diff):
            _add_term[k, 0, d](acc, diff, da, db, h)
        else:
            _add_term[k, 0, d](acc, 0.5 * a - 0.5 * b, da, db, h, 1)
        da = q - self._x[i]
        db = self._x[i + 1] - q
        comptime for j in range(1, k + 1):
            _add_term[k, j, d](acc, self._rows[j][i], da, db, h)
            comptime sign = -1.0 if (j + d) % 2 else 1.0
            _add_term[k, j, d](acc, sign * self._rows[j][i + 1], db, da, h)
        return _restore_scale(acc.terms.value(), acc.exponent)

    def _group[
        width: SIMDLength, //, d: Int
    ](
        self, q: SIMD[.float64, width], ids: SIMD[.int, width]
    ) raises InterpolationError -> SIMD[.float64, width]:
        comptime assert 0 <= d <= Self.order, "invalid Hermite derivative"
        comptime k = Self.order
        var a = _read(self._x, ids)
        var b = _read(self._x, ids + 1)
        var at_left = q.eq(a)
        var knot = at_left | q.eq(b)
        var exact = at_left.select(
            _read(self._rows[d], ids), _read(self._rows[d], ids + 1)
        )
        if knot.reduce_and():
            return exact
        var h = b - a
        var da = q - a
        var db = b - q
        var t = da / h
        var u = db / h
        var result = _constant_term[k, d](
            _read(self._rows[0], ids),
            _read(self._rows[0], ids + 1),
            t,
            u,
            h,
        )
        comptime for j in range(1, k + 1):
            var left = _basis[k, j, d](t, u) * _read(self._rows[j], ids)
            var right = _basis[k, j, d](u, t) * _read(self._rows[j], ids + 1)
            # Restore powers of physical distance instead of forming
            # h^j and dividing by h^d. Only one side can be very small.
            comptime if j >= d:
                comptime for _ in range(j - d):
                    left *= da
                    right *= db
            else:
                comptime for _ in range(d - j):
                    left /= h
                    right /= h
            comptime if (j + d) % 2:
                result += left - right
            else:
                result += left + right
        result = knot.select(exact, result)
        # Small powers, extreme spacings and very small observations
        # can lose a representable product to intermediate underflow.
        var fragile = (
            ~isfinite(result)
            | t.lt(1e-20)
            | u.lt(1e-20)
            | h.lt(1e-20)
            | h.gt(1e20)
        )
        if self._tiny or (fragile & ~knot).reduce_or():
            for lane in range(width):
                if not knot[lane] and (self._tiny or fragile[lane]):
                    result[lane] = self._scaled[d](q[lane], Int(ids[lane]))
        return result

    def _find(self, q: Float64) -> Int:
        return min(len(self) - 2, upper_bound(Span(self._x), q) - 1)

    def value(self, q: Float64) raises InterpolationError -> Float64:
        """Evaluate at a finite point of the closed domain in O(log n).

        Use constant scratch. Knot values are exact. Reject nonfinite
        results with arithmetic_failure.
        """
        _check_domain(q, self._x[0], self._x[len(self) - 1])
        return self._group[0](q, self._find(q))

    def derivative[
        d: Int = 1
    ](self, q: Float64) raises InterpolationError -> Float64:
        """As value for derivative d from 1 to the supplied order."""
        comptime assert 1 <= d <= Self.order, "invalid Hermite derivative"
        _check_domain(q, self._x[0], self._x[len(self) - 1])
        return self._group[d](q, self._find(q))

    def _batch[
        d: Int, width: Int, ordered: Bool
    ](
        self,
        queries: ImmSpan[Float64, _],
    ) raises InterpolationError -> List[
        Float64
    ]:
        comptime assert width in (
            1,
            2,
            4,
            8,
        ), "Hermite width must be 1, 2, 4 or 8"
        var n = len(self)
        for i in range(len(queries)):
            _check_domain(queries[i], self._x[0], self._x[n - 1])
            comptime if ordered:
                if i and queries[i] < queries[i - 1]:
                    raise InterpolationError.decreasing_query
        var cursor = 0

        def locate(q: Float64) {self, n, mut cursor} -> Int:
            comptime if ordered:
                while cursor < n - 2 and q >= self._x[cursor + 1]:
                    cursor += 1
                return cursor
            else:
                return self._find(q)

        var out = List[Float64](length=len(queries), fill=0)
        var i = 0
        comptime if width > 1:
            var qs = queries.unsafe_ptr()
            var dst = out.unsafe_ptr()
            while len(queries) - i >= width:
                # SAFETY: each full load and store lies in the live
                # query and output spans with scalar alignment.
                var group = qs.unsafe_load[width=width](i)
                var ids = SIMD[.int, width](0)
                comptime if ordered:
                    if group[width - 1] < self._x[cursor + 1]:
                        ids = SIMD[.int, width](cursor)
                    else:
                        comptime for lane in range(width):
                            ids[lane] = locate(group[lane])
                else:
                    # Each lane maintains x[lo] <= q <= x[hi].
                    # A bracket of length one remains unchanged.
                    var hi = SIMD[.int, width](n - 1)
                    while (hi - ids).gt(1).reduce_or():
                        var mid = ids + ((hi - ids) >> 1)
                        var move = _read(self._x, mid).le(group)
                        ids = move.select(mid, ids)
                        hi = move.select(hi, mid)
                dst.unsafe_store[width=width](i, self._group[d](group, ids))
                i += width
        while i < len(queries):
            out[i] = self._group[d](queries[i], locate(queries[i]))
            i += 1
        return out^

    def values[
        width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """Own one result per query in input order. Empty gives empty.

        Check all finite arguments and closed-domain membership first.
        Reject nonfinite results without publishing partial output.
        O(1+q log n) work for q queries, O(width) scratch and q outputs.
        Use widths 1, 2, 4 or 8. Borrow without mutation.
        """
        return self._batch[0, width, False](queries)

    def derivatives[
        d: Int = 1, width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """As values for derivative d from 1 to the supplied order."""
        comptime assert 1 <= d <= Self.order, "invalid Hermite derivative"
        return self._batch[d, width, False](queries)

    def values_sorted[
        width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """As values for nondecreasing queries in O(n+q) work.

        Check the domain then the order at each point before evaluation.
        Repetitions and empty inputs are valid.
        """
        return self._batch[0, width, True](queries)

    def derivatives_sorted[
        d: Int = 1, width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """As values_sorted for derivative d from 1 to the supplied order."""
        comptime assert 1 <= d <= Self.order, "invalid Hermite derivative"
        return self._batch[d, width, True](queries)


comptime QuinticHermite = HermiteSpline[2]
comptime SepticHermite = HermiteSpline[3]
