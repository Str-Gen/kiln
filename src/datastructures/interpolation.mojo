"""Checked scalar interpolation. See docs/interpolation.md."""

from std.collections import ImmSpan
from std.math import isfinite
from std.memory import bitcast
from .bounds import upper_bound


enum InterpolationError(Equatable, ImplicitlyCopyable, Writable):
    """Grid construction and evaluation failures."""

    case invalid_shape
    case invalid_axis
    case nonfinite_data
    case nonfinite_argument
    case out_of_domain
    case arithmetic_failure


def _observations(
    values: ImmSpan[Float64, _]
) raises InterpolationError -> List[Float64]:
    var result = List[Float64](capacity=len(values))
    for value in values:
        if not isfinite(value):
            raise InterpolationError.nonfinite_data
        result.append(value)
    return result^


struct _UniformAxis(ImplicitlyCopyable):
    var origin: Float64
    var spacing: Float64
    var last: Int
    var end: Float64

    def __init__(
        out self, origin: Float64, spacing: Float64, count: Int
    ) raises InterpolationError:
        if (
            count < 2
            or count > 1 << 53
            or not isfinite(origin)
            or not isfinite(spacing)
            or spacing <= 0
        ):
            raise InterpolationError.invalid_axis
        var prev = origin
        for i in range(1, count):
            var x = Float64(i).fma(spacing, origin)
            if not isfinite(x) or x <= prev or not isfinite(x - prev):
                raise InterpolationError.invalid_axis
            # The rounded normalized coordinate is monotone. Certifying
            # the knots bounds every interior lookup to a one-cell repair.
            var q = (x - origin) / spacing
            if not (Float64(i - 1) <= q and q < Float64(i + 1)):
                raise InterpolationError.invalid_axis
            prev = x
        self.origin = origin
        self.spacing = spacing
        self.last = count - 1
        self.end = prev

    def knot(self, index: Int) -> Float64:
        return Float64(index).fma(self.spacing, self.origin)

    def locate(
        self, x: Float64
    ) raises InterpolationError -> Tuple[Int, Float64]:
        if not isfinite(x):
            raise InterpolationError.nonfinite_argument
        if x < self.origin or x > self.end:
            raise InterpolationError.out_of_domain
        var i = min(Int((x - self.origin) / self.spacing), self.last - 1)
        var a = self.knot(i)
        var b = self.knot(i + 1)
        if x < a:
            i -= 1
            b = a
            a = self.knot(i)
        elif x > b:
            i += 1
            a = b
            b = self.knot(i + 1)
        return i, (x - a) / (b - a)


def _blend(a: Float64, b: Float64, t: Float64) -> Float64:
    # Preserve knots. Avoid an overflowing difference for opposite signs,
    # and avoid adding rounded same-sign weighted terms near Float64.max.
    if t == 0:
        return a
    if t == 1:
        return b
    if (a < 0) != (b < 0):
        return b.fma(t, (1 - t) * a)
    if t <= 0.5:
        return (b - a).fma(t, a)
    return (a - b).fma(1 - t, b)


struct BilinearGrid(Copyable, Movable):
    """Owned finite row-major grid with a checked uniform axis per dimension.

    For N=rows*cols, construction and copies take O(N) time and space.
    No queries mutate data, retain references or allocate. See
    docs/interpolation.md for the rounded grid and conditioning.
    """

    var _x: _UniformAxis
    var _y: _UniformAxis
    var _values: List[Float64]

    def __init__(
        out self,
        values: ImmSpan[Float64, _],
        rows: Int,
        cols: Int,
        dx: Float64 = 1,
        dy: Float64 = 1,
        x0: Float64 = 0,
        y0: Float64 = 0,
    ) raises InterpolationError:
        """Copy exactly rows*cols values without changing the input.

        Require at least two rows and columns. Check shape, then x and y
        axes, then values. Use positive finite steps and finite origins.
        Fused origin+i*step must yield finite increasing knots with finite
        offsets and normalized coordinates in [i-1,i+1).
        """
        if (
            rows < 2
            or cols < 2
            or len(values) // cols != rows
            or len(values) % cols
        ):
            raise InterpolationError.invalid_shape
        self._x = _UniformAxis(x0, dx, cols)
        self._y = _UniformAxis(y0, dy, rows)
        self._values = _observations(values)

    def value(
        self, x: Float64, y: Float64
    ) raises InterpolationError -> Float64:
        """Interpolate at finite x,y in the closed rectangle in O(1).

        Check the column coordinate x first, then the row coordinate y.
        No extrapolation. Knot queries reproduce stored values.
        """
        var (i, u) = self._x.locate(x)
        var (j, v) = self._y.locate(y)
        var stride = self._x.last + 1
        var p = j * stride + i
        var q = p + stride
        return _blend(
            _blend(self._values[p], self._values[p + 1], u),
            _blend(self._values[q], self._values[q + 1], u),
            v,
        )


def _abscissas(
    xs: ImmSpan[Float64, _]
) raises InterpolationError -> List[Float64]:
    # Caller has checked lengths. Only adjacent widths must be representable.
    var result = List[Float64](capacity=len(xs))
    for i in range(len(xs)):
        var x = xs[i]
        if not isfinite(x):
            raise InterpolationError.invalid_axis
        if i and (x <= xs[i - 1] or not isfinite(x - xs[i - 1])):
            raise InterpolationError.invalid_axis
        result.append(x)
    return result^


def _check_domain(
    x: Float64, low: Float64, high: Float64
) raises InterpolationError:
    if not isfinite(x):
        raise InterpolationError.nonfinite_argument
    if x < low or x > high:
        raise InterpolationError.out_of_domain


def _finite_result(x: Float64) raises InterpolationError -> Float64:
    if not isfinite(x):
        raise InterpolationError.arithmetic_failure
    return x


def _hermite[
    prime: Bool
](
    x: Float64,
    a: Float64,
    b: Float64,
    left: Float64,
    right: Float64,
    ml: Float64,
    mr: Float64,
) raises InterpolationError -> Float64:
    # Precondition a <= x <= b with finite positive h. Evaluate from the
    # nearer endpoint to preserve distances even one ulp from a knot.
    if x == a:
        return ml if prime else left
    if x == b:
        return mr if prime else right
    var h = b - a
    var da = x - a
    var db = b - x
    var forward = da <= db
    var d = min(da, db)
    var t = d / h
    var s = 1 - t
    var near = ml if forward else mr
    var far = mr if forward else ml
    comptime if prime:
        var slopes = ((1 - 3 * t) * s).fma(near, (t * (3 * t - 2)) * far)
        var weight = (6 * t) * s
        var diff = right - left
        if not isfinite(diff):
            diff = right / 2 - left / 2
            weight *= 2
        var secant = diff / h
        if not isfinite(secant):
            # A large secant can still yield a finite derivative near
            # a knot. Reserve headroom for cancellation against slopes.
            var part = (diff * (weight / 8)) / h
            return _finite_result(8 * (part + slopes / 8))
        return _finite_result(weight.fma(secant, slopes))
    else:
        var y = left if forward else right
        var other = right if forward else left
        var base: Float64
        if t < 1e-150:
            # t*t could underflow before scaling a large observation.
            base = ((other * t - y * t) * (3 - 2 * t)).fma(t, y)
        else:
            base = _blend(y, other, t * t * (3 - 2 * t))
        var correction = s * _blend(near, -far, t)
        return _finite_result(
            d.fma(correction if forward else -correction, base)
        )


struct CubicHermite(Copyable, Movable):
    """Piecewise cubic through finite values and derivatives on increasing knots.

    Store three independent copies. O(n) construction and copy time and
    space. Queries are read-only with no escaping references or allocation,
    taking O(log n) worst-case time and O(1) scratch. No extrapolation.
    """

    var _x: List[Float64]
    var _y: List[Float64]
    var _slopes: List[Float64]

    def __init__(
        out self,
        x: ImmSpan[Float64, _],
        values: ImmSpan[Float64, _],
        slopes: ImmSpan[Float64, _],
    ) raises InterpolationError:
        """Check equal lengths >= 2, then knots, values and supplied dy/dx.

        Require strictly increasing finite knots with finite adjacent
        differences. Input spans may alias and are unchanged on failure.
        """
        if len(x) < 2 or len(values) != len(x) or len(slopes) != len(x):
            raise InterpolationError.invalid_shape
        self._x = _abscissas(x)
        self._y = _observations(values)
        self._slopes = _observations(slopes)

    def _segment[
        prime: Bool
    ](self, i: Int, x: Float64) raises InterpolationError -> Float64:
        return _hermite[prime](
            x,
            self._x[i],
            self._x[i + 1],
            self._y[i],
            self._y[i + 1],
            self._slopes[i],
            self._slopes[i + 1],
        )

    def _interval(self, x: Float64) raises InterpolationError -> Int:
        var last = len(self._x) - 1
        _check_domain(x, self._x[0], self._x[last])
        return min(last - 1, upper_bound(Span(self._x), x) - 1)

    def value(self, x: Float64) raises InterpolationError -> Float64:
        """Evaluate at finite x in the closed interval. Return knot values
        exactly. Raise arithmetic_failure on nonfinite evaluation.
        """
        return self._segment[False](self._interval(x), x)

    def derivative(self, x: Float64) raises InterpolationError -> Float64:
        """Evaluate dy/dx for finite x in the closed interval. Return supplied
        slopes at knots. Raise arithmetic_failure on nonfinite evaluation.
        """
        return self._segment[True](self._interval(x), x)


def _secant(
    a: Float64, b: Float64, h: Float64
) raises InterpolationError -> Float64:
    var change = b - a
    var slope: Float64
    if isfinite(change):
        slope = change / h
    else:
        slope = ((b / 2 - a / 2) / h) * 2
    if not isfinite(slope) or (slope == 0 and a != b):
        raise InterpolationError.arithmetic_failure
    return slope


def _spline_slopes(
    axis: _UniformAxis,
    y: List[Float64],
    left: Optional[Float64],
    right: Optional[Float64],
) raises InterpolationError -> List[Float64]:
    # First store the secants. Reuse each slot for a transformed RHS
    # once both neighboring equations have read its original contents.
    var last = len(y) - 1
    var result = List[Float64](capacity=len(y))
    var peak = Float64(0)
    if left:
        peak = abs(left.value())
    if right:
        peak = max(peak, abs(right.value()))
    for i in range(last):
        var slope = _secant(y[i], y[i + 1], axis.knot(i + 1) - axis.knot(i))
        result.append(slope)
        peak = max(peak, abs(slope))
    result.append(0)
    # Reserve headroom for the solve, including the factor 3/2.
    var scale = Float64(1)
    if peak > 1e300:
        scale = 0.0625
    elif peak < 1e-200:
        scale = bitcast[.float64](UInt64(1535) << 52)

    var upper = List[Float64](capacity=last)
    var prev = result[0] * scale
    if left:
        result[0] = left.value() * scale
        upper.append(0)
    else:
        result[0] = 1.5 * prev
        upper.append(0.5)
    for i in range(1, last):
        var x0 = axis.knot(i - 1)
        var w = (axis.knot(i) - x0) / (axis.knot(i + 1) - x0)
        var current = result[i] * scale
        var low = 0.5 * (1 - w)
        var high = 0.5 * w
        var rhs = 1.5 * _blend(prev, current, w)
        var pivot = 1 - low * upper[i - 1]
        upper.append(high / pivot)
        result[i] = (-low).fma(result[i - 1], rhs) / pivot
        prev = current
    if right:
        result[last] = right.value() * scale
    else:
        result[last] = (1.5 * prev - 0.5 * result[last - 1]) / (
            1 - 0.5 * upper[last - 1]
        )
    for i in reversed(range(last)):
        result[i] = (-upper[i]).fma(result[i + 1], result[i])
    for i in range(len(result)):
        result[i] = _finite_result(result[i] / scale)
    if left:
        result[0] = left.value()
    if right:
        result[last] = right.value()
    return result^


struct UniformCubicSpline(Copyable, Movable):
    """C2 spline on a checked uniform grid with natural or clamped ends.

    Construction takes O(n) time and O(n) scratch. Store n observations
    and n slopes. Copies take O(n) time and space. Value and derivative
    queries take O(1) time and scratch, without mutation or retention.
    """

    var _axis: _UniformAxis
    var _values: List[Float64]
    var _slopes: List[Float64]

    def __init__(
        out self,
        values: ImmSpan[Float64, _],
        step: Float64 = 1,
        origin: Float64 = 0,
        left_slope: Optional[Float64] = None,
        right_slope: Optional[Float64] = None,
    ) raises InterpolationError:
        """Copy at least two finite observations. Source remains unchanged.

        Use the same axis checks as BilinearGrid. At either end omit a
        slope for zero second derivative, or supply finite dy/dx. Reject
        nonfinite secants, nonzero changes with zero rounded secant and
        nonfinite solved slopes as arithmetic_failure.
        """
        if len(values) < 2:
            raise InterpolationError.invalid_shape
        self._axis = _UniformAxis(origin, step, len(values))
        self._values = _observations(values)
        if (left_slope and not isfinite(left_slope.value())) or (
            right_slope and not isfinite(right_slope.value())
        ):
            raise InterpolationError.nonfinite_data
        self._slopes = _spline_slopes(
            self._axis, self._values, left_slope, right_slope
        )

    def _query[
        prime: Bool
    ](self, x: Float64) raises InterpolationError -> Float64:
        var (i, _) = self._axis.locate(x)
        return _hermite[prime](
            x,
            self._axis.knot(i),
            self._axis.knot(i + 1),
            self._values[i],
            self._values[i + 1],
            self._slopes[i],
            self._slopes[i + 1],
        )

    def value(self, x: Float64) raises InterpolationError -> Float64:
        """Value at finite x in the closed interval. Return observations
        exactly at knots. Raise arithmetic_failure on nonfinite evaluation.
        """
        return self._query[False](x)

    def derivative(self, x: Float64) raises InterpolationError -> Float64:
        """First derivative at finite x in the closed interval. Raise
        arithmetic_failure on nonfinite evaluation.
        """
        return self._query[True](x)
