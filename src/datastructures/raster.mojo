"""Borrowed grayscale raster windows. See docs/raster.md."""

from .dense_matrix import _fits


union RasterError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid raster shape, coordinates or underlying storage."""

    case invalid_shape()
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
