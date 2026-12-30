"""Affine coordinates and sampling of strided grayscale views."""

from std.math import abs, cos, fma, isfinite, sin, iota
from .big_rational import BigRational
from ._compensated import _compensated_add
from .raster import GrayView, RasterError, _raster_count


@inline(.always)
def _ordinary(x: Float64) -> Bool:
    # Products of two such values lie on a grid no finer than
    # 2^-770 and below 2^666. Every nonzero residual is normal.
    return x == 0 or 1e-100 <= abs(x) <= 1e100


@inline(.always)
def _minor(
    a: Float64, b: Float64, c: Float64, d: Float64
) -> Tuple[Float64, Bool]:
    var p = a * d
    var q = b * c
    var diff, residual = _compensated_add[1](p, 0, -q)
    return diff, fma(a, d, -p) == 0 and fma(b, c, -q) == 0 and residual == 0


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
        if (
            _ordinary(self._a)
            and _ordinary(self._b)
            and _ordinary(self._c)
            and _ordinary(self._d)
            and _ordinary(self._e)
            and _ordinary(self._f)
        ):
            var det, det_ok = _minor(self._a, self._b, self._c, self._d)
            var e, x_ok = _minor(self._c, self._d, self._e, self._f)
            var f, y_ok = _minor(self._b, self._a, self._f, self._e)
            if det_ok and x_ok and y_ok:
                if det == 0:
                    raise RasterError.arithmetic_failure()
                return Self(
                    self._d / det,
                    -self._b / det,
                    -self._c / det,
                    self._a / det,
                    e / det,
                    f / det,
                )
        return self._inverse_exact()

    @inline(.never)
    def _inverse_exact(self) raises RasterError -> Self:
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


trait GraySampler:
    """Static point sampler for immutable logical gray coordinates.

    Return an independent value or None outside the supported footprint.
    Implementations must not retain the view or change any input. A
    sampling call and conversion must take constant time and storage.
    """

    comptime Value: ImplicitlyCopyable & Deinitable

    @staticmethod
    def sample(
        image: GrayView[_], x: Float64, y: Float64
    ) -> Optional[Self.Value]:
        """Sample one point. Empty images and nonfinite points are missing."""
        ...

    @staticmethod
    def byte(value: Self.Value) -> UInt8:
        """Convert a present sample to one output byte."""
        ...


@inline(.always)
def _nearest(x: Float64, n: Int) -> Int:
    # Float64(Int.max) is 2^63. Admit only coordinates whose
    # truncation and possible unit increment both fit Int.
    if not (-0.5 < x < Float64(Int.max)):
        return -1
    var i = Int(x)
    i += Int(x - Float64(i) >= 0.5)
    return i if i < n else -1


struct NearestGray(GraySampler):
    """Round to the nearest pixel center, breaking ties away from zero."""

    comptime Value = UInt8

    @staticmethod
    @inline(.always)
    def sample(image: GrayView[_], x: Float64, y: Float64) -> Optional[UInt8]:
        """Copy the nearest byte in O(1) time and space. Read only.

        Return None if either rounded index is outside the image, the
        view is empty or the supplied coordinates are nonfinite.
        """
        var i = _nearest(x, image.width())
        var j = _nearest(y, image.height())
        if i < 0 or j < 0:
            return None
        return image._row(j)[i]

    @staticmethod
    def byte(value: UInt8) -> UInt8:
        """Return the sampled byte unchanged in O(1)."""
        return value


@inline(.always)
def _linear_axis(x: Float64, n: Int) -> Tuple[Int, Int, Float64]:
    if not (-1 <= x < Float64(Int.max)):
        return -1, -1, 0
    var i = Int(max(x, Float64(0)))
    if i >= n:
        return -1, -1, 0
    if x < 0 or i == n - 1:
        return i, i, 0
    return i, i + 1, x - Float64(i)


@inline(.always)
def _blend(a: Float64, b: Float64, t: Float64) -> Float64:
    return fma(t, b - a, a)


struct BilinearGray(GraySampler):
    """Sample the clamped edge fringe or interpolate four gray centers."""

    comptime Value = Float64

    @staticmethod
    @inline(.always)
    def sample(image: GrayView[_], x: Float64, y: Float64) -> Optional[Float64]:
        """Borrow for O(1) time and space. Return an independent intensity.

        On each axis accept [-1,extent), clamping to the first and
        last centers. Return None outside, on nonfinite inputs or for
        empty images. Interpolate horizontally, then vertically.
        """
        var i, j, u = _linear_axis(x, image.width())
        var p, q, v = _linear_axis(y, image.height())
        if i < 0 or p < 0:
            return None
        var top = image._row(p)
        var bottom = image._row(q)
        var a = _blend(Float64(top[i]), Float64(top[j]), u)
        var b = _blend(Float64(bottom[i]), Float64(bottom[j]), u)
        return min(Float64(255), max(Float64(0), _blend(a, b, v)))

    @staticmethod
    def byte(value: Float64) -> UInt8:
        """Clamp to [0,255] and round ties up in O(1). Map NaN to zero."""
        if not value > 0:
            return 0
        if value >= 255:
            return 255
        var i = Int(value)
        return UInt8(i + Int(value - Float64(i) >= 0.5))


@inline(.always)
def _rounded[w: Int](x: SIMD[.float64, w]) -> SIMD[.int, w]:
    var base = x.cast[.int]()
    return base + (x - base.cast[.float64]()).ge(0.5).cast[.int]()


@inline(.always)
def _interior[
    S: GraySampler, w: Int
](image: GrayView[_], x: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[
    .uint8, w
]:
    # The caller admits complete 2x2 neighborhoods. The validated
    # row pitch and offset put each index within the source span.
    var ptr = image._pixels.unsafe_ptr()
    var stride = image.stride()
    comptime if S == NearestGray:
        var idx = _rounded[w](x) + _rounded[w](y) * stride + image._offset
        return ptr.unsafe_gather[width=w](idx)
    else:
        var i = x.cast[.int]()
        var j = y.cast[.int]()
        var u = x - i.cast[.float64]()
        var v = y - j.cast[.float64]()
        var idx = i + j * stride + image._offset
        var a = ptr.unsafe_gather[width=w](idx).cast[.float64]()
        var b = ptr.unsafe_gather[width=w](idx + 1).cast[.float64]()
        var c = ptr.unsafe_gather[width=w](idx + stride).cast[.float64]()
        var d = ptr.unsafe_gather[width=w](idx + stride + 1).cast[.float64]()
        var top = fma(u, b - a, a)
        var bottom = fma(u, d - c, c)
        var level = fma(v, bottom - top, top)
        comptime V = SIMD[.float64, w]
        return _rounded[w](min(V(255), max(V(0), level))).cast[.uint8]()


@inline(.always)
def _sample_group[
    S: GraySampler, w: Int
](
    image: GrayView[_],
    transform: ImageAffine,
    x: Int,
    y: Int,
    mut dst: List[UInt8],
    base: Int,
) raises RasterError:
    var p, q = transform.map_lanes[w](
        iota[.float64, w](Float64(x)), SIMD[.float64, w](Float64(y))
    )
    comptime if w > 1 and (S == NearestGray or S == BilinearGray):
        if (
            p.ge(0)
            & q.ge(0)
            & p.lt(Float64(image.width() - 1))
            & q.lt(Float64(image.height() - 1))
        ).reduce_and():
            # Only complete output groups take this branch.
            dst.unsafe_ptr().unsafe_store(
                base + x, _interior[S, w](image, p, q)
            )
            return
    for j in range(w):
        var value = S.sample(image, p[j], q[j])
        if value:
            dst[base + x + j] = S.byte(value.value())


def _copy_translation[
    fringe: Bool
](
    image: GrayView[_],
    m: ImageAffine,
    width: Int,
    height: Int,
    mut dst: List[UInt8],
) -> Bool:
    # Under this sufficient size bound, each nonnegative destination
    # index plus the translation is exactly representable in binary64.
    comptime limit = 1 << 52
    if (
        m._a != 1
        or m._b != 0
        or m._c != 0
        or m._d != 1
        or max(width, height, image.width(), image.height()) > limit
        or abs(m._e) > Float64(limit)
        or abs(m._f) > Float64(limit)
    ):
        return False
    var dx = Int(m._e)
    var dy = Int(m._f)
    if Float64(dx) != m._e or Float64(dy) != m._f:
        return False
    # Both built-in policies copy integer centers. Bilinear sampling
    # also extends the first center to the integer coordinate -1.
    comptime low = -1 if fringe else 0
    var x0 = max(0, low - dx)
    var x1 = min(width, image.width() - dx)
    if x0 >= x1:
        return True
    var extra = x0 + dx < 0
    var start = x0 + Int(extra)
    for y in range(max(0, low - dy), min(height, image.height() - dy)):
        var src = image._row(max(0, y + dy))
        var base = y * width
        if extra:
            dst[base + x0] = src[0]
        if start < x1:
            Span(dst)[base + start : base + x1].copy_from(
                src[start + dx : x1 + dx].as_imm()
            )
    return True


def resample_gray[
    S: GraySampler = BilinearGray, lanes: Int = 8
](
    image: GrayView[_],
    dst_to_src: ImageAffine,
    width: Int,
    height: Int,
    *,
    background: UInt8 = 0,
) raises RasterError -> List[UInt8]:
    """Map destination centers to source coordinates and sample in row order.

    Require nonnegative extents and a representable byte count. For a
    nonempty result each extent must be <= 2^53. Missing points and
    empty sources give background. Empty outputs need no mapping. Fail
    on a nonfinite transformed coordinate. Read the source unchanged.
    Return fresh packed bytes. O(1+width*height) time and result space,
    O(lanes) extra storage. Choose 1, 2, 4, 8 or 16 lanes.
    """
    comptime assert lanes in (1, 2, 4, 8, 16), "invalid image resampling width"
    var count = _raster_count(width, height, 1)
    if not count:
        return List[UInt8]()
    if max(width, height) > (1 << 53):
        raise RasterError.output_too_large()
    var dst = List[UInt8](length=count, fill=background)
    if not image.width() or not image.height():
        return dst^
    comptime if lanes > 1 and (S == NearestGray or S == BilinearGray):
        if _copy_translation[S == BilinearGray](
            image, dst_to_src, width, height, dst
        ):
            return dst^
    var end = width - width % lanes
    for y in range(height):
        var base = y * width
        for x in range(0, end, lanes):
            _sample_group[S, lanes](image, dst_to_src, x, y, dst, base)
        for x in range(end, width):
            _sample_group[S, 1](image, dst_to_src, x, y, dst, base)
    return dst^
