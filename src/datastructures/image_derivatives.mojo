"""Signed Sobel derivatives of grayscale images."""

from std.bit import log2_floor
from std.collections import ImmSpan
from .scan import _shift_indices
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


trait _Fields:
    """Three symmetric matrix entries from a packed run of pixels."""

    comptime _bound: Int
    comptime _penalty: Bool

    def width(self) -> Int:
        ...

    def height(self) -> Int:
        ...

    def _entries[
        w: Int
    ](self, at: Int) -> Tuple[
        SIMD[.int64, w], SIMD[.int64, w], SIMD[.int64, w]
    ]:
        ...


struct SobelGradient[lanes: Int = 8](Copyable, Movable, _Fields):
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
        # Both outputs are fully written by the nonthrowing row pass.
        self._dx = List[Int16](unsafe_uninit_length=count)
        self._dy = List[Int16](unsafe_uninit_length=count)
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

    comptime _bound = 1020 * 1020
    comptime _penalty = True

    @inline(.always)
    def _entries[
        w: Int
    ](self, at: Int) -> Tuple[
        SIMD[.int64, w], SIMD[.int64, w], SIMD[.int64, w]
    ]:
        # Widen signed differences before forming structure tensor entries.
        # The caller admits the full run within both packed planes.
        var dx = self._dx.unsafe_ptr().unsafe_load[width=w](at).cast[.int32]()
        var dy = self._dy.unsafe_ptr().unsafe_load[width=w](at).cast[.int32]()
        return (
            (dx * dx).cast[.int64](),
            (dx * dy).cast[.int64](),
            (dy * dy).cast[.int64](),
        )


struct SobelHessian[lanes: Int = 8](Copyable, Movable, _Fields):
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
        # The two nonthrowing passes initialize each requested slot once.
        self._xx = List[Int16](unsafe_uninit_length=count)
        self._xy = List[Int16](unsafe_uninit_length=count)
        self._yy = List[Int16](unsafe_uninit_length=count)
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

    comptime _bound = 8160
    comptime _penalty = False

    @inline(.always)
    def _entries[
        w: Int
    ](self, at: Int) -> Tuple[
        SIMD[.int64, w], SIMD[.int64, w], SIMD[.int64, w]
    ]:
        # The caller admits the full run within the packed planes.
        return (
            self._xx.unsafe_ptr().unsafe_load[width=w](at).cast[.int64](),
            self._xy.unsafe_ptr().unsafe_load[width=w](at).cast[.int64](),
            self._yy.unsafe_ptr().unsafe_load[width=w](at).cast[.int64](),
        )


@inline(.always)
def _score[
    w: Int, penalty: Bool
](
    a: SIMD[.int64, w], b: SIMD[.int64, w], c: SIMD[.int64, w], k: Float64
) -> SIMD[.float64, w]:
    var xy = b.cast[.float64]()
    var score = a.cast[.float64]() * c.cast[.float64]() - xy * xy
    comptime if penalty:
        var trace = (a + c).cast[.float64]()
        score -= SIMD[.float64, w](k) * trace * trace
    return score


def _pointwise[
    F: _Fields, //, w: Int
](data: F, count: Int, k: Float64) -> List[Float64]:
    # The packed fields share one extent. Full blocks and the tail
    # cover that extent exactly, even when crossing row boundaries.
    var result = List[Float64](unsafe_uninit_length=count)
    var end = count - count % w
    for i in range(0, end, w):
        var a, b, c = data._entries[w](i)
        result.unsafe_ptr().unsafe_store(i, _score[w, F._penalty](a, b, c, k))
    for i in range(end, count):
        var a, b, c = data._entries[1](i)
        result[i] = _score[1, F._penalty](a, b, c, k)
    return result^


struct _Columns:
    """One packed plane per matrix entry, each just one row long."""

    var sums: List[Int64]
    var cols: Int

    def __init__(out self, cols: Int) raises RasterError:
        self.cols = cols
        self.sums = List[Int64](length=_raster_count(cols, 3, 8), fill=0)

    @inline(.always)
    def _add[
        F: _Fields, //, w: Int, add: Bool
    ](mut self, data: F, base: Int, x: Int):
        var a, b, c = data._entries[w](base + x)
        var dest = self.sums.unsafe_ptr()
        # The caller admits w columns within each of the three planes.
        comptime for j in range(3):
            var at = j * self.cols + x
            var previous = dest.unsafe_load[width=w](at)
            var term = (a, b, c)[j]
            comptime if add:
                dest.unsafe_store(at, previous + term)
            else:
                dest.unsafe_store(at, previous - term)

    def row[F: _Fields, //, w: Int, add: Bool](mut self, data: F, y: Int):
        var base = y * self.cols
        var x = 0
        while self.cols - x >= w:
            self._add[w, add](data, base, x)
            x += w
        while x < self.cols:
            self._add[1, add](data, base, x)
            x += 1

    @inline(.always)
    def _three[w: Int](self, x: Int) -> SIMD[.int64, w]:
        # A run of w complete 3-column windows needs w+2 inputs.
        var ptr = self.sums.unsafe_ptr()
        return (
            ptr.unsafe_load[width=w](x)
            + ptr.unsafe_load[width=w](x + 1)
            + ptr.unsafe_load[width=w](x + 2)
        )

    def triplets[
        w: Int, penalty: Bool
    ](self, mut result: List[Float64], base: Int, k: Float64):
        var n = self.cols - 2
        var end = n - n % w
        for x in range(0, end, w):
            var a = self._three[w](x)
            var b = self._three[w](x + self.cols)
            var c = self._three[w](x + 2 * self.cols)
            result.unsafe_ptr().unsafe_store(
                base + x, _score[w, penalty](a, b, c, k) / 81
            )
        for x in range(end, n):
            var a = self._three[1](x)
            var b = self._three[1](x + self.cols)
            var c = self._three[1](x + 2 * self.cols)
            result[base + x] = _score[1, penalty](a, b, c, k) / 81

    @inline(.always)
    def _slide[
        w: Int
    ](self, i: Int, side: Int, mut carry: Int64) -> SIMD[.int64, w]:
        # Each lane removes its old column and takes the one a window
        # ahead. Both runs fit in the active plane. Prefix differences
        # are differences of two complete window sums and fit Int64.
        var ptr = self.sums.unsafe_ptr()
        var block = ptr.unsafe_load[width=w](i + side) - ptr.unsafe_load[
            width=w
        ](i)
        comptime V = SIMD[.int64, w]
        comptime for j in range(log2_floor(w)):
            block += V(0).shuffle[mask=_shift_indices[w, 1 << j]()](block)
        var out = V(carry) + block
        carry += block[w - 1]
        return out

    def write[
        w: Int, penalty: Bool
    ](
        self,
        mut result: List[Float64],
        base: Int,
        side: Int,
        divisor: Float64,
        k: Float64,
    ):
        var a = Int64(0)
        var b = Int64(0)
        var c = Int64(0)
        var cols = self.cols
        for j in range(side):
            a += self.sums[j]
            b += self.sums[cols + j]
            c += self.sums[2 * cols + j]
        result[base] = _score[1, penalty](a, b, c, k) / divisor
        var n = cols - side
        var end = n - n % w
        for i in range(0, end, w):
            var x = self._slide[w](i, side, a)
            var y = self._slide[w](cols + i, side, b)
            var z = self._slide[w](2 * cols + i, side, c)
            var score = _score[w, penalty](x, y, z, k)
            result.unsafe_ptr().unsafe_store(
                base + 1 + i, score / SIMD[.float64, w](divisor)
            )
        for i in range(end, n):
            a += self.sums[i + side] - self.sums[i]
            b += self.sums[cols + i + side] - self.sums[cols + i]
            c += self.sums[2 * cols + i + side] - self.sums[2 * cols + i]
            result[base + 1 + i] = _score[1, penalty](a, b, c, k) / divisor


def _response[
    F: _Fields, //, lanes: Int
](data: F, r: Int, k: Float64) raises RasterError -> List[Float64]:
    comptime assert lanes in (1, 2, 4, 8, 16), "invalid image response width"
    if r < 0:
        raise RasterError.invalid_kernel()
    var cols = data.width()
    var rows = data.height()
    var count = _raster_count(cols, rows, 8)
    var small = min(cols, rows)
    if small == 0 or r > (small - 1) // 2:
        return List[Float64](length=count, fill=0)
    if r == 0:
        return _pointwise[lanes](data, count, k)
    # A fitting square cannot exceed the checked image area.
    var side = 2 * r + 1
    var area = side * side
    if area > (1 << 53) // F._bound:
        raise RasterError.output_too_large()
    var divisor = Float64(area) * Float64(area)
    var sums = _Columns(cols)
    var result = List[Float64](length=count, fill=0)
    for y in range(side - 1):
        sums.row[lanes, True](data, y)
    for y in range(r, rows - r):
        if y > r:
            sums.row[lanes, False](data, y - r - 1)
        sums.row[lanes, True](data, y + r)
        if r == 1:
            sums.triplets[lanes, F._penalty](result, y * cols + r, k)
        else:
            sums.write[lanes, F._penalty](
                result, y * cols + r, side, divisor, k
            )
    return result^


def hessian_response[
    w: Int, //, lanes: Int = 4
](image: SobelHessian[w], radius: Int = 0) raises RasterError -> List[Float64]:
    """Return determinants of box-mean Hessians in a new row-major list.

    Use a nonnegative radius, zero on incomplete windows, an empty
    result for zero pixels and widths 1, 2, 4, 8 or 16. Reject a
    fitting square whose area exceeds 2^53 // 8160 or storage limits.
    Read only. O(1+N) time and result space, O(1+columns) workspace.
    """
    return _response[lanes](image, radius, 0)


def harris_response[
    w: Int, //, lanes: Int = 4
](
    image: SobelGradient[w], radius: Int = 1, k: Float64 = 0.04
) raises RasterError -> List[Float64]:
    """Return Harris scores of mean gradient outer products in row order.

    Read only. Use a nonnegative radius, 0 <= k <= 1/4, and 1, 2, 4,
    8 or 16 lanes. Zero incomplete windows. Reject fitting areas above
    2^53 // 1040400 and unrepresentable buffers. O(1+N) work and
    owned result space, O(1+columns) workspace. Empty for zero pixels.
    """
    if not (0 <= k <= 0.25):
        raise RasterError.invalid_kernel()
    return _response[lanes](image, radius, k)
