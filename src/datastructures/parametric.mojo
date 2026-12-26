"""Owned vector curves on finite controls with independent SIMD queries."""

from std.collections import Array, ImmSpan
from std.math import frexp, isfinite, sqrt
from std.sys import simd_width_of
from ._knot_lookup import _read, _intervals
from .interpolation import (
    InterpolationError,
    _check_domain,
    _blend,
    _secant,
    _hermite,
    _Weight,
    _ScaledSum,
    _restore_scale,
)


trait CurvePoints(Sized):
    """Finite control table with a fixed positive coordinate count.

    Length is nonnegative. Read each point in O(dimension) or less.
    Keep the sequence stable throughout a curve constructor.
    """

    comptime dimension: Int

    def point(self, i: Int) -> Array[Float64, Self.dimension]:
        """Return point i by value. Called only with 0 <= i < len(self)."""
        ...


@fieldwise_init
struct _PointSpan[d: Int, origin: ImmOrigin](CurvePoints):
    comptime dimension = Self.d
    var data: ImmSpan[Array[Float64, Self.d], Self.origin]

    def __len__(self) -> Int:
        return len(self.data)

    def point(self, i: Int) -> Array[Float64, Self.d]:
        return self.data[i].copy()


def _copy_points[
    d: Int
](p: Some[CurvePoints], minimum: Int) raises InterpolationError -> List[
    Array[Float64, d]
]:
    comptime assert d > 0, "positive curve dimension required"
    comptime assert (
        type_of(p).dimension == d
    ), "control point dimension mismatch"
    var n = len(p)
    if n < minimum:
        raise InterpolationError.invalid_shape
    var out = List[Array[Float64, d]](capacity=n)
    for i in range(n):
        var point = p.point(i)
        for k in range(d):
            if not isfinite(point[k]):
                raise InterpolationError.nonfinite_data
        out.append(rebind[Array[Float64, d]](point).copy())
    return out^


def _path_batch[
    d: Int, w: Int
](
    times: ImmSpan[Float64, _],
    high: Float64,
    evaluate: Some[
        def(
            SIMD[.float64, w]
        ) raises InterpolationError -> Array[SIMD[.float64, w], d]
    ],
) raises InterpolationError -> List[Array[Float64, d]]:
    comptime assert w in (1, 2, 4, 8), "invalid curve width"
    for t in times:
        _check_domain(t, 0.0, high)
    comptime P = Array[Float64, d]
    var out = List[P](capacity=len(times))
    var i = 0
    while i < len(times):
        var count = min(w, len(times) - i)
        var group = SIMD[.float64, w](times[i])
        if count == w:
            # SAFETY: exactly w live parameters remain in this group.
            group = times.unsafe_ptr().unsafe_load[width=w](i)
        else:
            # Duplicate a valid query in unused lanes of the last group.
            for j in range(1, count):
                group[j] = times[i + j]
        var block = evaluate(group)
        for lane in range(count):
            var point = P(fill=0)
            for k in range(d):
                point[k] = block[k][lane]
            out.append(point^)
        i += count
    return out^


@inline(.always)
def _mix[
    w: SIMDLength
](a: SIMD[.float64, w], b: SIMD[.float64, w], t: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # Interpolate from the nearer endpoint. Opposite signs can make
    # a finite convex combination overflow in the subtraction.
    var close = t.le(0.5)
    var x = close.select(a, b)
    var y = close.select(b, a)
    var u = close.select(t, 1 - t)
    return _mix_near(x, y, u)


@inline(.always)
def _mix_near[
    w: SIMDLength
](x: SIMD[.float64, w], y: SIMD[.float64, w], u: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    var diff = y - x
    var result = diff.fma(u, x)
    if not isfinite(diff).reduce_and():
        result = isfinite(diff).select(result, y.fma(u, (1 - u) * x))
    return u.eq(0).select(x, result)


def _scaled_sum[
    d: Int
](
    p: List[Array[Float64, d]], k: Int, t: Float64
) raises InterpolationError -> Float64:
    # Very long polygons can have endpoint shares below the smallest
    # subnormal even when their products with the controls are significant.
    # Form unnormalized Bernstein weights from adjacent ratios, tracking
    # powers of two separately in both the numerator and denominator.
    var n = len(p)
    var u = min(t, 1 - t)
    var mass = _ScaledSum()
    var total = _ScaledSum()
    var weight = _Weight(0.5, 1)
    for i in range(n):
        var x = p[i if t <= 0.5 else n - 1 - i][k]
        mass.add(weight.fraction, weight.exponent)
        if x != 0:
            var y = frexp(x)
            total.add(weight.fraction * y[0], weight.exponent + Int(y[1]))
        if i + 1 < n:
            weight = weight.multiply(Float64(n - 1 - i) * u).divide(
                Float64(i + 1) * (1 - u)
            )
    return _restore_scale(
        total.terms.value() / mass.terms.value(), total.exponent - mass.exponent
    )


struct BezierCurve[dimension: Int](Copyable, Movable, Sized):
    """Bézier polynomial of degree n-1 in a positive fixed dimension d.

    Own finite Float64 controls and adjacent differences. Construction
    and copying cost O(nd) time and space. Evaluations are read-only,
    return owned coordinates and retain no input or scratch references.
    """

    comptime Point = Array[Float64, Self.dimension]
    var _p: List[Self.Point]
    var _diff: List[Self.Point]
    var _scale: Self.Point

    def __init__(out self, points: Some[CurvePoints]) raises InterpolationError:
        """Copy n >= 2 points, rejecting invalid_shape and nonfinite_data.

        Read each point once in order and leave the table unchanged.
        """
        self._p = _copy_points[Self.dimension](points, 2)
        var n = len(self._p)
        self._diff = List[Self.Point](capacity=n - 1)
        self._scale = Self.Point(fill=Float64(n - 1))
        for i in range(n - 1):
            var delta = Self.Point(fill=0)
            for k in range(Self.dimension):
                delta[k] = self._p[i + 1][k] - self._p[i][k]
                if not isfinite(delta[k]):
                    self._scale[k] = 2 * Float64(n - 1)
            self._diff.append(delta^)
        # One common factor per coordinate keeps differences finite
        # while allowing cancellation before restoring the scale.
        for k in range(Self.dimension):
            if self._scale[k] != Float64(n - 1):
                for i in range(n - 1):
                    self._diff[i][k] = self._p[i + 1][k] / 2 - self._p[i][k] / 2

    def __init__(
        out self, points: ImmSpan[Self.Point, _]
    ) raises InterpolationError:
        """Copy a borrowed span of fixed arrays with the same checks."""
        self = Self(_PointSpan(points))

    def __len__(self) -> Int:
        """Number of control points in O(1)."""
        return len(self._p)

    def _group[
        w: SIMDLength, //, prime: Bool
    ](self, t: SIMD[.float64, w]) raises InterpolationError -> Array[
        SIMD[.float64, w], Self.dimension
    ]:
        comptime V = SIMD[.float64, w]
        var out = Array[V, Self.dimension](fill=V(0))
        var n = len(self) - Int(prime)
        ref data = self._diff if prime else self._p
        if n > 4:
            # Work from the far endpoint toward the nearer one. In a
            # suffix of the Bernstein expansion, fraction is the first
            # coefficient's share of the suffix mass. Adding the preceding
            # term only needs the adjacent coefficient ratio.
            var forward = t.le(0.5)
            var u = forward.select(t, 1 - t)
            var fraction = V(1)
            for k in range(Self.dimension):
                out[k] = forward.select(V(data[n - 1][k]), V(data[0][k]))
            for i in range(n - 1, 0, -1):
                var a = fraction * ((1 - u) * Float64(i))
                var b = u * Float64(n - i)
                var small = a.le(b)
                var r = small.select(a, b) / (a + b)
                fraction = small.select(r, 1 - r)
                for k in range(Self.dimension):
                    var p = forward.select(V(data[i - 1][k]), V(data[n - i][k]))
                    var x = small.select(out[k], p)
                    var y = small.select(p, out[k])
                    out[k] = _mix_near(x, y, r)
            # The last fraction is (1-u)^(n-1). At u<=1/2 and n<=900
            # every share remains in the normal Float64 range.
            if n > 900 and fraction.lt(1e-280).reduce_or():
                for j in range(w):
                    if fraction[j] < 1e-280:
                        for k in range(Self.dimension):
                            out[k][j] = _scaled_sum(data, k, t[j])
        for k in range(Self.dimension):
            var v = out[k]
            if n <= 4:
                v = V(data[0][k])
                # The common linear, quadratic and cubic cases fit in
                # registers. No list allocation for the reduction.
                if n > 1:
                    var b = V(data[1][k])
                    v = _mix(v, b, t)
                    if n > 2:
                        var c = V(data[2][k])
                        b = _mix(b, c, t)
                        v = _mix(v, b, t)
                        if n > 3:
                            c = _mix(c, V(data[3][k]), t)
                            b = _mix(b, c, t)
                            v = _mix(v, b, t)
            comptime if prime:
                v *= self._scale[k]
                if self._scale[k] != Float64(n):
                    # A distant overflow may have halved a subnormal
                    # endpoint. Use the original local difference there.
                    v = t.eq(0).select(
                        V((self._p[1][k] - self._p[0][k]) * Float64(n)), v
                    )
                    v = t.eq(1).select(
                        V((self._p[n][k] - self._p[n - 1][k]) * Float64(n)), v
                    )
            if not isfinite(v).reduce_and():
                raise InterpolationError.arithmetic_failure
            out[k] = v
        return out^

    def value(self, t: Float64) raises InterpolationError -> Self.Point:
        """Evaluate at finite t in [0,1] in O(d n) work and O(d) space.

        Preserve endpoints. Reject invalid arguments and nonfinite results.
        """
        _check_domain(t, 0, 1)
        return self._group[False](t)

    def tangent(self, t: Float64) raises InterpolationError -> Self.Point:
        """As value for the derivative with respect to t, including endpoints.
        """
        _check_domain(t, 0, 1)
        return self._group[True](t)

    def _batch[
        w: Int, prime: Bool
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        if not len(times):
            return List[Self.Point]()

        def evaluate(
            t: SIMD[.float64, w]
        ) raises InterpolationError {self} -> Array[
            SIMD[.float64, w], Self.dimension
        ]:
            return self._group[prime](t)

        return _path_batch[Self.dimension, w](times, 1, evaluate)

    def values[
        width: Int = simd_width_of[Float64]()
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        """Own one value per input parameter in order. Empty gives empty.

        Borrow without mutation. Check all arguments before evaluation.
        O(1+q d n) work, O(d width) scratch and O(qd) result space.
        Width may be 1, 2, 4 or 8. No partial result on failure.
        """
        return self._batch[width, False](times)

    def tangents[
        width: Int = simd_width_of[Float64]()
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        """As values for derivatives with respect to the input parameter."""
        return self._batch[width, True](times)


def _chord[
    d: Int
](
    a: Array[Float64, d], b: Array[Float64, d]
) raises InterpolationError -> Float64:
    # Square root of Euclidean length. Scale before squaring to avoid
    # overflow and underflow, even for an overflowing coordinate change.
    var largest = Float64(0)
    for k in range(d):
        largest = max(largest, abs(a[k] - b[k]))
    if largest == 0:
        raise InterpolationError.invalid_axis
    var factor = Float64(1)
    if not isfinite(largest):
        factor = 2
        largest = 0
        for k in range(d):
            largest = max(largest, abs(a[k] / 2 - b[k] / 2))
    var squares = Float64(0)
    for k in range(d):
        var x = (a[k] / factor - b[k] / factor) / largest
        squares = x.fma(x, squares)
    return sqrt(largest) * sqrt(factor * sqrt(squares))


struct CatmullRom[dimension: Int](Copyable, Movable, Sized):
    """Centripetal path through n >= 4 finite controls in dimension d > 0.

    For both open and closed paths the outer controls wrap cyclically.
    Store each knot and its tangent once. Construction, storage and
    copying cost O(nd). Evaluations retain no references to input data.
    """

    comptime Point = Array[Float64, Self.dimension]
    comptime _Columns = Array[List[Float64], Self.dimension]
    var _x: List[Float64]
    var _y: Self._Columns
    var _dy: Self._Columns
    var _n: Int

    def __init__(
        out self, points: Some[CurvePoints], *, closed: Bool = False
    ) raises InterpolationError:
        """Copy controls once in order and optionally return to the start.

        Reject invalid_shape or nonfinite_data. Require distinct
        consecutive controls, including last and first, and a finite
        strictly increasing parameter axis. Otherwise raise invalid_axis.
        A nonrepresentable secant raises arithmetic_failure.
        """
        var p = _copy_points[Self.dimension](points, 4)
        var n = len(p)
        self._n = n
        var count = n + Int(closed)
        self._x = List[Float64](capacity=count)
        self._x.append(0)
        for i in range(1, n):
            var h = _chord(p[i - 1], p[i])
            var next = self._x[i - 1] + h
            if next <= self._x[i - 1] or not isfinite(next):
                raise InterpolationError.invalid_axis
            self._x.append(next)
        var seam = _chord(p[n - 1], p[0])
        if closed:
            var finish = self._x[n - 1] + seam
            if finish <= self._x[n - 1] or not isfinite(finish):
                raise InterpolationError.invalid_axis
            self._x.append(finish)
            seam = finish - self._x[n - 1]
        self._y = Self._Columns()
        self._dy = Self._Columns()
        for k in range(Self.dimension):
            self._y[k].reserve(count)
            self._dy[k].reserve(count)
            var h = seam
            var incoming = _secant(p[n - 1][k], p[0][k], h)
            for i in range(n):
                var j = i + 1 if i + 1 < n else 0
                var right = self._x[j] - self._x[i] if j else seam
                var outgoing = _secant(p[i][k], p[j][k], right)
                # The opposite interval weights each secant. Interpolate
                # from the heavier side so a tiny ratio survives rounding.
                var slope = _blend(
                    incoming, outgoing, h / (h + right)
                ) if h <= right else _blend(
                    outgoing, incoming, right / (h + right)
                )
                self._y[k].append(p[i][k])
                self._dy[k].append(slope)
                incoming = outgoing
                h = right
            if closed:
                self._y[k].append(p[0][k])
                self._dy[k].append(self._dy[k][0])

    def __init__(
        out self, points: ImmSpan[Self.Point, _], *, closed: Bool = False
    ) raises InterpolationError:
        """Copy a borrowed span of fixed arrays with the same checks."""
        self = Self(_PointSpan(points), closed=closed)

    def __len__(self) -> Int:
        """Number of supplied points, excluding a closing copy, in O(1)."""
        return self._n

    def parameter(self, i: Int) raises InterpolationError -> Float64:
        """Knot i in O(1), raising out_of_domain outside [0,len(self))."""
        if i < 0 or i >= len(self):
            raise InterpolationError.out_of_domain
        return self._x[i]

    def max_parameter(self) -> Float64:
        """Last allowed parameter, including the closing edge if present. O(1).
        """
        return self._x[len(self._x) - 1]

    def _group[
        w: SIMDLength, //, prime: Bool
    ](self, q: SIMD[.float64, w]) raises InterpolationError -> Array[
        SIMD[.float64, w], Self.dimension
    ]:
        comptime V = SIMD[.float64, w]
        var out = Array[V, Self.dimension](fill=V(0))
        var ids = _intervals(self._x, q)
        var a = _read(self._x, ids)
        var b = _read(self._x, ids + 1)
        var h = b - a
        var da = q - a
        var db = b - q
        var forward = da.le(db)
        var d = forward.select(da, db)
        var knot = d.eq(0)
        if knot.reduce_and():
            var exact = forward.select(ids, ids + 1)
            for k in range(Self.dimension):
                comptime if prime:
                    out[k] = _read(self._dy[k], exact)
                else:
                    out[k] = _read(self._y[k], exact)
            return out^
        var t = d / h
        var u = 1 - t
        for k in range(Self.dimension):
            var left = _read(self._y[k], ids)
            var right = _read(self._y[k], ids + 1)
            var ml = _read(self._dy[k], ids)
            var mr = _read(self._dy[k], ids + 1)
            var near = forward.select(ml, mr)
            var far = forward.select(mr, ml)
            var result: V
            comptime if prime:
                var correction = ((1 - 3 * t) * u).fma(
                    near, (t * (3 * t - 2)) * far
                )
                result = (6 * t * u).fma((right - left) / h, correction)
                result = knot.select(near, result)
            else:
                var y = forward.select(left, right)
                var other = forward.select(right, left)
                var base = _mix(y, other, t * t * (3 - 2 * t))
                var slopes = u * _mix(near, -far, t)
                result = d.fma(forward.select(slopes, -slopes), base)
                result = knot.select(y, result)
            var fragile = (~isfinite(result) | t.lt(1e-150)) & ~knot
            if fragile.reduce_or():
                for j in range(w):
                    if fragile[j]:
                        result[j] = _hermite[prime](
                            q[j], a[j], b[j], left[j], right[j], ml[j], mr[j]
                        )
            out[k] = result
        return out^

    def value(self, s: Float64) raises InterpolationError -> Self.Point:
        """Evaluate at finite s in [0,max_parameter()] in O(log n+d).

        Return exact coordinates at knots, using O(d) scratch. Reject
        invalid parameters and nonfinite results.
        """
        _check_domain(s, 0, self.max_parameter())
        return self._group[False](s)

    def tangent(self, s: Float64) raises InterpolationError -> Self.Point:
        """As value for the first derivative with respect to s."""
        _check_domain(s, 0, self.max_parameter())
        return self._group[True](s)

    def _batch[
        w: Int, prime: Bool
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        def evaluate(
            s: SIMD[.float64, w]
        ) raises InterpolationError {self} -> Array[
            SIMD[.float64, w], Self.dimension
        ]:
            return self._group[prime](s)

        return _path_batch[Self.dimension, w](
            times, self.max_parameter(), evaluate
        )

    def values[
        width: Int = simd_width_of[Float64]()
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        """Own one value per input parameter in order. Empty gives empty.

        Borrow without mutation. Check all arguments before evaluation.
        O(1+q(log n+d)) work, O(d width) scratch and O(qd) result space.
        Width may be 1, 2, 4 or 8. No partial result on failure.
        """
        return self._batch[width, False](times)

    def tangents[
        width: Int = simd_width_of[Float64]()
    ](self, times: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Self.Point
    ]:
        """As values for derivatives with respect to the input parameter."""
        return self._batch[width, True](times)
