"""Affine coordinates and sampling of strided grayscale views."""

from std.math import cos, fma, isfinite, sin
from .big_rational import BigRational
from .raster import RasterError


struct ImageAffine(Equatable, ImplicitlyCopyable):
    """Finite binary64 image map (a*x+c*y+e, b*x+d*y+f).

    Coordinates are in pixel centers, increasing right and down.
    All methods take O(1) time and space for binary64, return new
    values and retain no storage. Reject nonfinite coefficients or
    results with RasterError.arithmetic_failure().
    """

    var _a: Float64
    var _b: Float64
    var _c: Float64
    var _d: Float64
    var _e: Float64
    var _f: Float64

    def __init__(
        out self,
        a: Float64 = 1,
        b: Float64 = 0,
        c: Float64 = 0,
        d: Float64 = 1,
        e: Float64 = 0,
        f: Float64 = 0,
    ) raises RasterError:
        """Store six coefficients, defaulting to identity. Singular maps are allowed.
        """
        if not (
            isfinite(a)
            and isfinite(b)
            and isfinite(c)
            and isfinite(d)
            and isfinite(e)
            and isfinite(f)
        ):
            raise RasterError.arithmetic_failure()
        self._a = a
        self._b = b
        self._c = c
        self._d = d
        self._e = e
        self._f = f

    @staticmethod
    def translation(x: Float64, y: Float64) raises RasterError -> Self:
        """Translate the origin by (x,y) in O(1)."""
        return Self(1, 0, 0, 1, x, y)

    @staticmethod
    def scale(x: Float64, y: Float64) raises RasterError -> Self:
        """Scale about the origin. Zero and negative factors are allowed."""
        return Self(x, 0, 0, y, 0, 0)

    @staticmethod
    def rotation(radians: Float64) raises RasterError -> Self:
        """Rotate clockwise in image coordinates about the origin."""
        if not isfinite(radians):
            raise RasterError.arithmetic_failure()
        var c = cos(radians)
        var s = sin(radians)
        return Self(c, s, -s, c, 0, 0)

    @inline(.always)
    def map_lanes[
        w: Int
    ](
        self, x: SIMD[.float64, w], y: SIMD[.float64, w]
    ) raises RasterError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        """Map 1, 2, 4, 8 or 16 pairs. Reject the whole group on failure."""
        comptime assert w in (1, 2, 4, 8, 16), "invalid image mapping width"
        comptime V = SIMD[.float64, w]
        var p = fma(V(self._a), x, fma(V(self._c), y, V(self._e)))
        var q = fma(V(self._b), x, fma(V(self._d), y, V(self._f)))
        if not (isfinite(p) & isfinite(q)).reduce_and():
            raise RasterError.arithmetic_failure()
        return p, q

    def map(
        self, x: Float64, y: Float64
    ) raises RasterError -> Tuple[Float64, Float64]:
        """Map a finite point with two nested fused operations per coordinate.
        """
        return self.map_lanes[1](x, y)

    def then(self, other: Self) raises RasterError -> Self:
        """Return the map applying self first, then other. Round the coefficients.
        """
        var e, f = other.map(self._e, self._f)
        return Self(
            fma(other._a, self._a, other._c * self._b),
            fma(other._b, self._a, other._d * self._b),
            fma(other._a, self._c, other._c * self._d),
            fma(other._b, self._c, other._d * self._d),
            e,
            f,
        )

    def inverse(self) raises RasterError -> Self:
        """Round the exact inverse coefficients once to nearest, ties even.

        A zero determinant or overflowing coefficient raises
        RasterError.arithmetic_failure(). Exact work may allocate.
        """
        try:
            var a = BigRational.from_float64(self._a)
            var b = BigRational.from_float64(self._b)
            var c = BigRational.from_float64(self._c)
            var d = BigRational.from_float64(self._d)
            var e = BigRational.from_float64(self._e)
            var f = BigRational.from_float64(self._f)
            var det = a * d - b * c
            if not det:
                raise RasterError.arithmetic_failure()
            return Self(
                (d / det).to_float64(),
                (-b / det).to_float64(),
                (-c / det).to_float64(),
                (a / det).to_float64(),
                ((c * f - d * e) / det).to_float64(),
                ((b * e - a * f) / det).to_float64(),
            )
        except:
            raise RasterError.arithmetic_failure()
