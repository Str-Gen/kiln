"""Borrowed 8-bit color rows and packed output. See docs/color.md."""

from std.bit import byte_swap
from std.memory import bitcast
from std.sys import Endian, simd_width_of
from ._wire_groups import _ByteRoute, _wire_map, _load_packed, _write_packed
from std.collections import MutSpan, ImmSpan
from .raster import GrayView, RasterError, _raster_count, _rectangle


enum PixelOrder(Equatable, ImplicitlyCopyable, Writable):
    """Memory order of the stored bytes. Alpha is straight when present."""

    case rgb
    case bgr
    case rgba
    case bgra

    def channels(self) -> Int:
        """Return the number of bytes per pixel."""
        return 4 if self == Self.rgba or self == Self.bgra else 3

    def _blue_first(self) -> Bool:
        return self == Self.bgr or self == Self.bgra


struct RGBA8(Equatable, ImplicitlyCopyable):
    """An owned pixel in semantic channel order with straight alpha."""

    var red: UInt8
    var green: UInt8
    var blue: UInt8
    var alpha: UInt8

    def __init__(
        out self, red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255
    ):
        """Use opaque alpha by default."""
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha

    def __eq__(self, other: Self) -> Bool:
        return (
            self.red == other.red
            and self.green == other.green
            and self.blue == other.blue
            and self.alpha == other.alpha
        )

    def _black(self) -> Self:
        var a = Int(self.alpha)
        return Self(
            UInt8((Int(self.red) * a + 127) // 255),
            UInt8((Int(self.green) * a + 127) // 255),
            UInt8((Int(self.blue) * a + 127) // 255),
        )


struct ColorView[mut: Bool, //, origin: Origin[mut=mut]](ImplicitlyCopyable):
    """Borrow a rectangle of interleaved pixels with a signed byte stride.

    Copies and windows alias the original storage. Keep it alive without
    resizing. Construction, access and windows use O(1) time and space.
    Coordinates and widths count pixels. Row offsets and strides count bytes.
    """

    var _bytes: GrayView[Self.origin]
    var _order: PixelOrder

    def __init__(
        out self,
        pixels: Span[UInt8, Self.origin],
        width: Int,
        height: Int,
        *,
        order: PixelOrder = PixelOrder.rgb,
        stride: Optional[Int] = None,
        offset: Int = 0,
    ) raises RasterError:
        """Check shape and row size, then bounds and disjointness as in GrayView.
        """
        var n = order.channels()
        if width < 0 or height < 0 or width > Int.max // n:
            raise RasterError.invalid_shape()
        self._bytes = GrayView(
            pixels, width * n, height, stride=stride, offset=offset
        )
        self._order = order

    def width(self) -> Int __accesses(none Self.origin):
        """Logical pixel columns."""
        return self._bytes.width() // self._order.channels()

    def height(self) -> Int __accesses(none Self.origin):
        """Logical rows."""
        return self._bytes.height()

    def stride(self) -> Int __accesses(none Self.origin):
        """Byte step between rows or zero when unused."""
        return self._bytes.stride()

    def order(self) -> PixelOrder __accesses(none Self.origin):
        """Return the channel layout."""
        return self._order

    def row(
        self, y: Int
    ) raises RasterError -> Span[UInt8, Self.origin] __accesses(
        none Self.origin
    ):
        """Borrow active bytes in storage order, with the original mutability.
        """
        return self._bytes.row(y)

    def window(
        self, x: Int, y: Int, width: Int, height: Int
    ) raises RasterError -> Self:
        """Alias a contained rectangle. Validate both axes even on empty views.
        """
        _rectangle(self.width(), self.height(), x, y, width, height)
        var n = self._order.channels()
        var child = self
        child._bytes = self._bytes.window(x * n, y, width * n, height)
        return child

    def _get(self, x: Int, y: Int) -> RGBA8:
        var n = self._order.channels()
        var i = x * n
        var row = self._bytes._row(y)
        var a = row[i + 3] if n == 4 else UInt8(255)
        if self._order._blue_first():
            return RGBA8(row[i + 2], row[i + 1], row[i], a)
        return RGBA8(row[i], row[i + 1], row[i + 2], a)

    def __getitem__(self, x: Int, y: Int) raises RasterError -> RGBA8:
        """Read an owned pixel. A three-channel source supplies opaque alpha."""
        if x < 0 or x >= self.width() or y < 0 or y >= self.height():
            raise RasterError.out_of_bounds()
        return self._get(x, y)

    def set_pixel(
        self, x: Int, y: Int, pixel: RGBA8
    ) raises RasterError where Self.mut:
        """Store raw channels after checking both axes. Skip alpha on RGB and BGR.
        """
        if x < 0 or x >= self.width() or y < 0 or y >= self.height():
            raise RasterError.out_of_bounds()
        var row = self._bytes._row(y)
        # SAFETY: the Self.mut constraint requires a mutable backing
        # span. As in Span.fill, make this known to the pointer type.
        # The local view covers exactly the validated row.
        var writable = Span(
            unsafe_ptr=row.unsafe_ptr().unsafe_mut_cast[True](), length=len(row)
        )
        _put(writable, x, self._order, pixel)


def _put(row: MutSpan[UInt8, _], x: Int, order: PixelOrder, c: RGBA8):
    var n = order.channels()
    var i = n * x
    var reverse = order._blue_first()
    row[i] = c.blue if reverse else c.red
    row[i + 1] = c.green
    row[i + 2] = c.red if reverse else c.blue
    if n == 4:
        row[i + 3] = c.alpha


def _width[w: Int]():
    comptime assert w in (1, 2, 4, 8, 16), "invalid color width"


@fieldwise_init
struct _Pixels[w: Int](ImplicitlyCopyable):
    # W straight pixels. A widened lane fits any product or weighted sum.
    comptime V = SIMD[.uint32, Self.w]
    var r: Self.V
    var g: Self.V
    var b: Self.V
    var a: Self.V

    @staticmethod
    @inline(.always)
    def load(row: ImmSpan[UInt8, _], x: Int, order: PixelOrder) -> Self:
        # SAFETY: the caller checked a complete group of w pixels in
        # this row. The three-byte reader stays within those 3w bytes.
        var raw: Self.V
        var alpha = Self.V(255)
        if order.channels() == 3:
            raw = bitcast[.uint32, Self.w](
                _load_packed[3, 4, Self.w, Endian.little, _ByteRoute.expand](
                    row.unsafe_ptr(), 3 * x
                )
            )
        else:
            raw = bitcast[.uint32, Self.w](
                row.unsafe_ptr().unsafe_load[width=4 * Self.w](4 * x)
            )
            comptime if Endian.native() != Endian.little:
                raw = byte_swap(raw)
            alpha = raw >> 24
        var lo = raw & 255
        var mid = (raw >> 8) & 255
        var hi = (raw >> 16) & 255
        if order._blue_first():
            return Self(hi, mid, lo, alpha)
        return Self(lo, mid, hi, alpha)

    @staticmethod
    @inline(.always)
    def _multiply(value: Self.V, alpha: Self.V) -> Self.V:
        # Round the product divided by 255 exactly for all byte inputs.
        var t = value * alpha + 128
        return (t + (t >> 8)) >> 8

    @inline(.always)
    def composite(self) -> Self:
        return Self(
            Self._multiply(self.r, self.a),
            Self._multiply(self.g, self.a),
            Self._multiply(self.b, self.a),
            Self.V(255),
        )

    @inline(.always)
    def store(self, dst: MutSpan[UInt8, _], i: Int, order: PixelOrder):
        var lo = self.r
        var hi = self.b
        if order._blue_first():
            lo, hi = hi, lo
        var raw = lo | (self.g << 8) | (hi << 16)
        # SAFETY: i is a pixel offset and the caller reserved and
        # initialized every byte of this full group in the destination.
        if order.channels() == 3:
            comptime mask = _wire_map[
                3, 4, Self.w, Endian.little, _ByteRoute.pack
            ]()
            var bytes = bitcast[.uint8, 4 * Self.w](raw).shuffle[mask=mask]()
            _write_packed[3, 4, Self.w](dst.unsafe_ptr(), 3 * i, bytes)
        else:
            raw |= self.a << 24
            comptime if Endian.native() != Endian.little:
                raw = byte_swap(raw)
            dst.unsafe_ptr().unsafe_store[width=4 * Self.w](
                4 * i, bitcast[.uint8, 4 * Self.w](raw)
            )


def rgb_to_gray[
    width: Int = min(16, simd_width_of[UInt32]())
](image: ColorView[_]) raises RasterError -> List[UInt8]:
    """Own packed luminance in row order. Composite straight alpha on black.

    Use 14-bit integer weights 4915, 9667 and 1802. O(N+1) time and
    output space, O(width) temporary values for widths 1, 2, 4, 8 or 16.
    """
    _width[width]()
    var count = _raster_count(image.width(), image.height(), 1)
    var output = List[UInt8](length=count, fill=0)
    if count:
        for y in range(image.height()):
            var i = 0
            comptime if width > 1:
                var row = image._bytes._row(y).as_imm()
                while image.width() - i >= width:
                    var pixels = _Pixels[width].load(row, i, image.order())
                    if image.order().channels() == 4:
                        pixels = pixels.composite()
                    var gray = (
                        4915 * pixels.r
                        + 9667 * pixels.g
                        + 1802 * pixels.b
                        + 8192
                    ) >> 14
                    # SAFETY: this full group fits the allocated raster.
                    output.unsafe_ptr().unsafe_store[width=width](
                        y * image.width() + i, gray.cast[DType.uint8]()
                    )
                    i += width
            for x in range(i, image.width()):
                var c = image._get(x, y)
                if image.order().channels() == 4:
                    c = c._black()
                output[y * image.width() + x] = UInt8(
                    (
                        4915 * Int(c.red)
                        + 9667 * Int(c.green)
                        + 1802 * Int(c.blue)
                        + 8192
                    )
                    >> 14
                )
    return output^


def split_rgb[
    width: Int = min(16, simd_width_of[UInt32]())
](image: ColorView[_]) raises RasterError -> Tuple[
    List[UInt8], List[UInt8], List[UInt8]
]:
    """Copy the raw red, green and blue planes, omitting any alpha.

    Return three independent packed lists in O(N+1) time and output space.
    Use O(width) temporary values for widths 1, 2, 4, 8 or 16.
    """
    _width[width]()
    var count = _raster_count(image.width(), image.height(), 1)
    var r = List[UInt8](length=count, fill=0)
    var g = List[UInt8](length=count, fill=0)
    var b = List[UInt8](length=count, fill=0)
    if count:
        for y in range(image.height()):
            var pos = 0
            comptime if width > 1:
                var row = image._bytes._row(y).as_imm()
                while image.width() - pos >= width:
                    var pixels = _Pixels[width].load(row, pos, image.order())
                    var offset = y * image.width() + pos
                    # SAFETY: all three planes have the same validated size.
                    r.unsafe_ptr().unsafe_store[width=width](
                        offset, pixels.r.cast[DType.uint8]()
                    )
                    g.unsafe_ptr().unsafe_store[width=width](
                        offset, pixels.g.cast[DType.uint8]()
                    )
                    b.unsafe_ptr().unsafe_store[width=width](
                        offset, pixels.b.cast[DType.uint8]()
                    )
                    pos += width
            for x in range(pos, image.width()):
                var c = image._get(x, y)
                var i = y * image.width() + x
                r[i] = c.red
                g[i] = c.green
                b[i] = c.blue
    return r^, g^, b^


def interleave_rgb[
    width: Int = min(16, simd_width_of[UInt32]())
](
    red: GrayView[_],
    green: GrayView[_],
    blue: GrayView[_],
    *,
    order: PixelOrder = PixelOrder.rgb,
) raises RasterError -> List[UInt8]:
    """Pack equally shaped planes with optional opaque alpha.

    Validate shapes then byte count. Own the result in logical row order.
    O(N+1) time and output space. O(width) work space at 1, 2, 4, 8 or 16.
    """
    _width[width]()
    var cols = red.width()
    var rows = red.height()
    if (
        cols != green.width()
        or cols != blue.width()
        or rows != green.height()
        or rows != blue.height()
    ):
        raise RasterError.invalid_shape()
    var n = order.channels()
    var count = _raster_count(cols, rows, n)
    var output = List[UInt8](length=n * count, fill=0)
    if count:
        var dest = Span(output)
        for y in range(rows):
            var r = red._row(y)
            var g = green._row(y)
            var b = blue._row(y)
            var i = 0
            comptime if width > 1:
                while cols - i >= width:
                    # SAFETY: shape equality gives width active bytes on
                    # each plane, independently of stride or offset.
                    var pixels = _Pixels[width](
                        r.unsafe_ptr()
                        .unsafe_load[width=width](i)
                        .cast[DType.uint32](),
                        g.unsafe_ptr()
                        .unsafe_load[width=width](i)
                        .cast[DType.uint32](),
                        b.unsafe_ptr()
                        .unsafe_load[width=width](i)
                        .cast[DType.uint32](),
                        SIMD[.uint32, width](255),
                    )
                    pixels.store(dest, y * cols + i, order)
                    i += width
            for x in range(i, cols):
                _put(dest, y * cols + x, order, RGBA8(r[x], g[x], b[x]))
    return output^


def gray_to_rgb[
    width: Int = min(16, simd_width_of[UInt32]())
](image: GrayView[_]) raises RasterError -> List[UInt8]:
    """Replicate each byte into packed RGB. Same bounds and widths as interleave_rgb.
    """
    var pixels: ImmSpan[UInt8, _] = image._pixels
    var plane = GrayView(
        pixels,
        image.width(),
        image.height(),
        stride=image.stride(),
        offset=image._offset,
    )
    return interleave_rgb[width](plane, plane, plane)


def convert_color[
    width: Int = min(16, simd_width_of[UInt32]())
](image: ColorView[_], order: PixelOrder) raises RasterError -> List[UInt8]:
    """Own packed pixels in the requested order. Check output size first.

    Preserve straight alpha, add opaque alpha or composite onto black
    when dropping alpha. O(N+1) time and result space, O(width) work
    space for widths 1, 2, 4, 8 or 16.
    """
    _width[width]()
    var n = order.channels()
    var count = _raster_count(image.width(), image.height(), n)
    if count and image.order() == order:
        var flat = List[UInt8](capacity=count * n)
        for y in range(image.height()):
            flat.extend(image._bytes._row(y).as_imm())
        return flat^
    var output = List[UInt8](length=n * count, fill=0)
    if count:
        var dest = Span(output)
        for y in range(image.height()):
            var i = 0
            comptime if width > 1:
                var row = image._bytes._row(y).as_imm()
                while image.width() - i >= width:
                    var pixels = _Pixels[width].load(row, i, image.order())
                    if n == 3 and image.order().channels() == 4:
                        pixels = pixels.composite()
                    pixels.store(dest, y * image.width() + i, order)
                    i += width
            for x in range(i, image.width()):
                var c = image._get(x, y)
                if n == 3 and image.order().channels() == 4:
                    c = c._black()
                _put(dest, y * image.width() + x, order, c)
    return output^
