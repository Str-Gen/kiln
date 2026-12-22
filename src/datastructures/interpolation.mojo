"""Checked scalar interpolation. See docs/interpolation.md."""

from std.collections import ImmSpan
from std.math import isfinite


enum InterpolationError(Equatable, ImplicitlyCopyable, Writable):
    """Grid construction and evaluation failures."""

    case invalid_shape
    case invalid_axis
    case nonfinite_data
    case nonfinite_argument
    case out_of_domain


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
