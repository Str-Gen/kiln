"""Signed Sobel derivatives of grayscale images."""

from std.collections import ImmSpan
from .raster import EdgeMode, GrayView, RasterError, _raster_count, _neighbor


@inline(.always)
def _load[
    dtype: DType, //, w: Int
](data: ImmSpan[Scalar[dtype], _], base: Int, x: Int) -> SIMD[.int16, w]:
    if base < 0 or x < 0:
        return SIMD[.int16, w](0)
    # Interior groups include a one-pixel margin. Scalar boundary
    # indices are already mapped to a valid coordinate or the sentinel.
    return data.unsafe_ptr().unsafe_load[width=w](base + x).cast[.int16]()


@inline(.always)
def _group[
    dtype: DType, //, w: Int, both: Bool
](
    data: ImmSpan[Scalar[dtype], _],
    top: Int,
    middle: Int,
    bottom: Int,
    left: Int,
    x: Int,
    right: Int,
    at: Int,
    mut dx: List[Int16],
    mut dy: List[Int16],
):
    var tl = _load[w](data, top, left)
    var tc = _load[w](data, top, x)
    var tr = _load[w](data, top, right)
    var bl = _load[w](data, bottom, left)
    var bc = _load[w](data, bottom, x)
    var br = _load[w](data, bottom, right)
    var diagonal = br - tl
    var opposite = tr - bl
    var vertical = diagonal - opposite + 2 * (bc - tc)
    # Every requested plane contains the full group at this offset.
    comptime if both:
        var ml = _load[w](data, middle, left)
        var mr = _load[w](data, middle, right)
        var horizontal = diagonal + opposite + 2 * (mr - ml)
        dx.unsafe_ptr().unsafe_store(at, horizontal)
    dy.unsafe_ptr().unsafe_store(at, vertical)


def _sobel[
    dtype: DType, //, w: Int, both: Bool
](
    data: ImmSpan[Scalar[dtype], _],
    cols: Int,
    rows: Int,
    stride: Int,
    offset: Int,
    edge: EdgeMode,
    mut dx: List[Int16],
    mut dy: List[Int16],
):
    comptime assert w in (1, 2, 4, 8, 16), "invalid image derivative width"
    if not cols or not rows:
        return
    for y in range(rows):
        var a = _neighbor(y, -1, rows, edge)
        var b = _neighbor(y, 1, rows, edge)
        var top = offset + a * stride if a >= 0 else -1
        var middle = offset + y * stride
        var bottom = offset + b * stride if b >= 0 else -1
        var first = y * cols
        _group[1, both](
            data,
            top,
            middle,
            bottom,
            _neighbor(0, -1, cols, edge),
            0,
            _neighbor(0, 1, cols, edge),
            first,
            dx,
            dy,
        )
        var x = 1
        while cols - x > w:
            _group[w, both](
                data, top, middle, bottom, x - 1, x, x + 1, first + x, dx, dy
            )
            x += w
        while x < cols:
            _group[1, both](
                data,
                top,
                middle,
                bottom,
                x - 1,
                x,
                _neighbor(x, 1, cols, edge),
                first + x,
                dx,
                dy,
            )
            x += 1


struct SobelGradient[lanes: Int = 8](Copyable, Movable):
    """Owned unnormalized Sobel dx and dy planes in row-major order.

    Positive x points right and positive y down. Read a GrayView in
    logical row order. Keep no input alias. Copies own both planes.
    Widths 1, 2, 4, 8 and 16 agree exactly.
    """

    var _cols: Int
    var _rows: Int
    var _edge: EdgeMode
    var _dx: List[Int16]
    var _dy: List[Int16]

    def __init__(
        out self, image: GrayView[_], *, edge: EdgeMode = EdgeMode.zero
    ) raises RasterError:
        """Compute both planes in O(1+N) time and storage for N pixels.

        Empty views retain their dimensions. Check storage before
        allocation. Use zero, clamped or reflected edge extension.
        """
        self._cols = image.width()
        self._rows = image.height()
        self._edge = edge
        var count = _raster_count(self._cols, self._rows, 2)
        self._dx = List[Int16](length=count, fill=0)
        self._dy = List[Int16](length=count, fill=0)
        _sobel[Self.lanes, True](
            image._pixels.as_imm(),
            self._cols,
            self._rows,
            image.stride(),
            image._offset,
            edge,
            self._dx,
            self._dy,
        )

    def width(self) -> Int:
        """Return the input width in O(1)."""
        return self._cols

    def height(self) -> Int:
        """Return the input height in O(1)."""
        return self._rows

    def dx(self) -> ImmSpan[Int16, origin_of(self._dx[0])]:
        """Borrow all horizontal differences in O(1), empty for no pixels."""
        return self._dx[:]

    def dy(self) -> ImmSpan[Int16, origin_of(self._dy[0])]:
        """Borrow all vertical differences in O(1), empty for no pixels."""
        return self._dy[:]


struct SobelHessian[lanes: Int = 8](Copyable, Movable):
    """Owned signed second differences from a Sobel gradient.

    Apply the same border convention to the first derivative planes.
    Use the vertical derivative of dx for the mixed entry, including
    borders. Copies own all three packed row-major planes.
    """

    var _cols: Int
    var _rows: Int
    var _xx: List[Int16]
    var _xy: List[Int16]
    var _yy: List[Int16]

    def __init__[w: Int](out self, g: SobelGradient[w]) raises RasterError:
        """Read g without retaining it. O(1+N) work and storage for N pixels.

        Empty views retain their shape. Each plane has the size already
        admitted by g. Choose 1, 2, 4, 8 or 16 lanes independently of g.
        """
        self._cols = g.width()
        self._rows = g.height()
        var count = _raster_count(self._cols, self._rows, 2)
        self._xx = List[Int16](length=count, fill=0)
        self._xy = List[Int16](length=count, fill=0)
        self._yy = List[Int16](length=count, fill=0)
        _sobel[Self.lanes, True](
            g.dx(),
            self._cols,
            self._rows,
            self._cols,
            0,
            g._edge,
            self._xx,
            self._xy,
        )
        # Only the vertical derivative of dy is needed.
        var unused = List[Int16]()
        _sobel[Self.lanes, False](
            g.dy(),
            self._cols,
            self._rows,
            self._cols,
            0,
            g._edge,
            unused,
            self._yy,
        )

    def width(self) -> Int:
        """Return the input width in O(1)."""
        return self._cols

    def height(self) -> Int:
        """Return the input height in O(1)."""
        return self._rows

    def dxx(self) -> ImmSpan[Int16, origin_of(self._xx[0])]:
        """Borrow all horizontal second differences in O(1), possibly empty."""
        return self._xx[:]

    def dxy(self) -> ImmSpan[Int16, origin_of(self._xy[0])]:
        """Borrow all mixed second differences in O(1), possibly empty."""
        return self._xy[:]

    def dyy(self) -> ImmSpan[Int16, origin_of(self._yy[0])]:
        """Borrow all vertical second differences in O(1), possibly empty."""
        return self._yy[:]
