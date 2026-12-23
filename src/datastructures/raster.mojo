"""Borrowed grayscale raster windows. See docs/raster.md."""

from std.collections import ImmSpan
from std.math import isfinite
from std.sys import size_of
from .dense_matrix import _fits


union RasterError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid raster shape, coordinates or underlying storage."""

    case invalid_shape()
    case invalid_kernel()
    case arithmetic_failure()
    case output_too_large()
    case accumulation_overflow(Int, Int)
    case storage_bounds()
    case overlapping_rows()
    case out_of_bounds()


def _rectangle(
    columns: Int, rows: Int, x: Int, y: Int, width: Int, height: Int
) raises RasterError:
    if width < 0 or height < 0:
        raise RasterError.invalid_shape()
    if x < 0 or x > columns or y < 0 or y > rows:
        raise RasterError.out_of_bounds()
    if width > columns - x or height > rows - y:
        raise RasterError.out_of_bounds()


struct GrayView[mut: Bool, //, origin: Origin[mut=mut]](ImplicitlyCopyable):
    """Alias a byte rectangle, respecting the backing span's origin.

    Copies, windows and rows preserve mutability. All aliases observe
    writes. Keep the owner alive without resizing during use. Descriptors
    take O(1) space and never copy pixels.
    """

    var _pixels: Span[UInt8, Self.origin]
    var _width: Int
    var _height: Int
    var _stride: Int
    var _offset: Int

    def __init__(
        out self,
        pixels: Span[UInt8, Self.origin],
        width: Int,
        height: Int,
        *,
        stride: Optional[Int] = None,
        offset: Int = 0,
    ) raises RasterError:
        """Check storage for offset + y*stride + x in O(1) without access.

        Require nonnegative dimensions and offset in [0,len(pixels)].
        Active rows must fit and be disjoint. Signed stride defaults to
        width. Empty views and single rows have zero effective stride.
        """
        if width < 0 or height < 0:
            raise RasterError.invalid_shape()
        if offset < 0 or offset > len(pixels):
            raise RasterError.storage_bounds()
        var pitch = stride.or_else(width) if width and height > 1 else 0
        if width and height:
            var after = len(pixels) - offset
            if width > after or not _fits(height, pitch, offset, after - width):
                raise RasterError.storage_bounds()
            if height > 1 and pitch > -width and pitch < width:
                raise RasterError.overlapping_rows()
        self._pixels = pixels
        self._width = width
        self._height = height
        self._stride = pitch
        self._offset = offset

    def width(self) -> Int __accesses(none Self.origin):
        """Return the column count, including zero, in O(1)."""
        return self._width

    def height(self) -> Int __accesses(none Self.origin):
        """Return the row count, including zero, in O(1)."""
        return self._height

    def stride(self) -> Int __accesses(none Self.origin):
        """Return the signed byte step or zero when unused in O(1)."""
        return self._stride

    def __getitem__(
        self, x: Int, y: Int
    ) raises RasterError -> ref[Self.origin] UInt8 __accesses(none Self.origin):
        """Borrow one pixel in O(1). Reject coordinates outside the view."""
        if x < 0 or x >= self._width or y < 0 or y >= self._height:
            raise RasterError.out_of_bounds()
        return self._pixels[self._offset + y * self._stride + x]

    def _row(
        self, y: Int
    ) -> Span[UInt8, Self.origin] __accesses(none Self.origin):
        var start = self._offset + y * self._stride
        return self._pixels[start : start + self._width]

    def row(
        self, y: Int
    ) raises RasterError -> Span[UInt8, Self.origin] __accesses(
        none Self.origin
    ):
        """Borrow one possibly empty row in O(1). Require 0<=y<height."""
        if y < 0 or y >= self._height:
            raise RasterError.out_of_bounds()
        return self._row(y)

    def rows(self) -> GrayRows[Self.origin] __accesses(none Self.origin):
        """Create an independent O(1) cursor over all height rows."""
        return GrayRows(self)

    def window(
        self, x: Int, y: Int, width: Int, height: Int
    ) raises RasterError -> Self __accesses(none Self.origin):
        """Return an O(1) alias of a contained nonnegative rectangle.

        Allow empty axes through their upper boundaries. Check both axes
        even for empty rectangles. Do not touch the underlying pixels.
        """
        _rectangle(self._width, self._height, x, y, width, height)
        var child = self
        if width and height:
            child._offset = self._offset + y * self._stride + x
        if width == 0 or height <= 1:
            child._stride = 0
        child._width = width
        child._height = height
        return child


struct GrayRows[mut: Bool, //, origin: Origin[mut=mut]](
    ImplicitlyCopyable, Iterable, Iterator, Sized
):
    """Borrow rows in logical order. Advancing a copy leaves others in place."""

    comptime Element = Span[UInt8, Self.origin]
    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = Self

    var _image: GrayView[Self.origin]
    var _index: Int

    def __init__(
        out self, image: GrayView[Self.origin]
    ) __accesses(none Self.origin):
        """Start at logical row zero in O(1), retaining the borrow."""
        self._image = image
        self._index = 0

    def __len__(self) -> Int:
        """Return remaining rows in O(1), zero at exhaustion."""
        return self._image.height() - self._index

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Copy the current position in O(1) without advancing."""
        return self.copy()

    def __next__(mut self) raises StopIteration -> Self.Element:
        """Advance and borrow a row in O(1), or raise at exhaustion."""
        if self._index == self._image.height():
            raise StopIteration()
        var i = self._index
        self._index += 1
        return self._image._row(i)


def _raster_count(
    width: Int, height: Int, item_size: Int
) raises RasterError -> Int:
    if width < 0 or height < 0:
        raise RasterError.invalid_shape()
    if height and width > Int.max // item_size // height:
        raise RasterError.output_too_large()
    return width * height


struct SummedAreaTable[dtype: DType = DType.uint64](Copyable, Movable):
    """Owned row-major inclusive prefix sums. Copies are independent."""

    comptime Value = SIMD[Self.dtype, 1]
    var _width: Int
    var _height: Int
    var _table: List[Self.Value]

    def __init__(out self, image: GrayView[_]) raises RasterError:
        """Snapshot N pixels in O(1+N) time and storage, O(1) scratch.

        Require an unsigned 8, 16, 32 or 64 bit accumulator. Check size
        and every addition. Empty axes require no cells. Report the first
        failed prefix in row order. Never mutate or retain the image.
        """
        comptime assert Self.dtype in (
            DType.uint8,
            DType.uint16,
            DType.uint32,
            DType.uint64,
        ), "unsigned 8, 16, 32 or 64 bit accumulator required"
        var w = image.width()
        var h = image.height()
        var count = _raster_count(w, h, size_of[Self.Value]())
        var data = List[Self.Value](capacity=count)
        if count:
            var largest = ~Self.Value(0)
            for y in range(h):
                var row = image._row(y)
                var partial = Self.Value(0)
                for x in range(w):
                    var value = row[x].cast[Self.dtype]()
                    if value > largest - partial:
                        raise RasterError.accumulation_overflow(x, y)
                    partial += value
                    var above = Self.Value(0)
                    if y:
                        above = data[len(data) - w]
                    if above > largest - partial:
                        raise RasterError.accumulation_overflow(x, y)
                    data.append(above + partial)
        self._width = w
        self._height = h
        self._table = data^

    def width(self) -> Int:
        """Return the original number of columns in O(1)."""
        return self._width

    def height(self) -> Int:
        """Return the original number of rows in O(1)."""
        return self._height

    def _strip(self, x: Int, end: Int, row: Int) -> Self.Value:
        # Sum of columns [x,end) from the top through the indicated row.
        var base = self._width * row
        var total = self._table[base + end - 1]
        if x:
            total -= self._table[base + x - 1]
        return total

    def rectangle_sum(
        self, x: Int, y: Int, width: Int, height: Int
    ) raises RasterError -> Self.Value:
        """Return a contained rectangle's exact sum, zero for empty.

        Check both axes. Preserve the table. O(1) time and scratch.
        """
        _rectangle(self._width, self._height, x, y, width, height)
        if width == 0 or height == 0:
            return 0
        var result = self._strip(x, x + width, y + height - 1)
        if y:
            result -= self._strip(x, x + width, y - 1)
        return result


enum EdgeMode(Equatable, ImplicitlyCopyable, Writable):
    """Outside samples are zero, repeated endpoints or reflected neighbors."""

    case zero
    case clamp
    case reflect


def _check_kernel(taps: ImmSpan[Float64, _]) raises RasterError:
    if len(taps) == 0:
        raise RasterError.invalid_kernel()
    for value in taps:
        if not isfinite(value):
            raise RasterError.invalid_kernel()


def _neighbor(at: Int, delta: Int, n: Int, edge: EdgeMode) -> Int:
    # Form the sum only when in bounds. For reflection count traversals
    # of the distance between endpoints, without doubling n-1.
    if delta >= -at and delta < n - at:
        return at + delta
    if edge == EdgeMode.zero:
        return -1
    var left = delta < 0
    if n == 1 or edge == EdgeMode.clamp:
        return 0 if left else n - 1
    var distance = -(at + delta) if left else delta - (n - 1 - at)
    var turns = distance // (n - 1)
    var phase = distance % (n - 1)
    if (turns % 2 == 0) == left:
        return phase
    return n - 1 - phase


def separable_convolution(
    image: GrayView[_],
    horizontal: ImmSpan[Float64, _],
    vertical: ImmSpan[Float64, _],
    *,
    edge: EdgeMode = EdgeMode.zero,
) raises RasterError -> List[Float64]:
    """Convolve rows then columns. Return packed, unrounded samples.

    Require finite nonempty kernels of lengths a,b. Tap j samples at
    displacement floor(length/2)-j. Use increasing tap order with FMA.
    Borrow without mutation. Empty axes yield no output. Reject size
    overflow and nonfinite sums. For N pixels use O((1+N)(a+b)) work
    and N temporary values beyond N owned results.
    """
    _check_kernel(horizontal)
    _check_kernel(vertical)
    var w = image.width()
    var h = image.height()
    var count = _raster_count(w, h, size_of[Float64]())
    if not count:
        return List[Float64]()
    var temp = List[Float64](capacity=count)
    for y in range(h):
        var row = image._row(y)
        for x in range(w):
            var total = Float64(0)
            for i in range(len(horizontal)):
                var sx = _neighbor(x, len(horizontal) // 2 - i, w, edge)
                if sx >= 0:
                    total = horizontal[i].fma(Float64(row[sx]), total)
            if not isfinite(total):
                raise RasterError.arithmetic_failure()
            temp.append(total)
    var result = List[Float64](capacity=count)
    for y in range(h):
        for x in range(w):
            var total = Float64(0)
            for j in range(len(vertical)):
                var sy = _neighbor(y, len(vertical) // 2 - j, h, edge)
                if sy >= 0:
                    total = vertical[j].fma(temp[sy * w + x], total)
            if not isfinite(total):
                raise RasterError.arithmetic_failure()
            result.append(total)
    return result^


comptime _Coordinate = SIMD[DType.int128, 1]


def _bracket(i: Int, src: Int, dst: Int) -> Tuple[Int, Int, _Coordinate]:
    # Center mapped to source coordinates in units of 1/(2*dst).
    var numerator = (2 * _Coordinate(i) + 1) * _Coordinate(src) - _Coordinate(
        dst
    )
    if numerator <= 0:
        return (0, 0, _Coordinate(0))
    var scale = 2 * _Coordinate(dst)
    var left = Int(numerator // scale)
    if left >= src - 1:
        return (src - 1, src - 1, _Coordinate(0))
    return (left, left + 1, numerator % scale)


def bilinear_resize(
    image: GrayView[_], width: Int, height: Int
) raises RasterError -> List[UInt8]:
    """Map pixel centers, clamp at endpoints, then round halves upward.

    Return a fresh packed rectangle. Require nonnegative dimensions and
    a representable byte count. Empty output needs no source pixels.
    Nonempty output requires both source extents positive. Borrow the
    image unchanged. O(1+width*height) time, O(1) scratch beyond output.
    """
    var count = _raster_count(width, height, 1)
    if not count:
        return List[UInt8]()
    if image.width() == 0 or image.height() == 0:
        raise RasterError.invalid_shape()
    var result = List[UInt8](capacity=count)
    var dx = 2 * _Coordinate(width)
    var dy = 2 * _Coordinate(height)
    var denominator = dx * dy
    for y in range(height):
        var (y0, y1, b) = _bracket(y, image.height(), height)
        var upper = image._row(y0)
        var lower = image._row(y1)
        for x in range(width):
            var (x0, x1, a) = _bracket(x, image.width(), width)
            var top = (
                _Coordinate(upper[x0]) * (dx - a) + _Coordinate(upper[x1]) * a
            )
            var bottom = (
                _Coordinate(lower[x0]) * (dx - a) + _Coordinate(lower[x1]) * a
            )
            var total = top * (dy - b) + bottom * b
            result.append(UInt8((total + denominator // 2) // denominator))
    return result^
