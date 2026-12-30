"""Clipped equalization at actual tile centers. See docs/intensity.md."""

from std.collections import ImmSpan, MutSpan
from std.math import iota
from std.sys import size_of
from .raster import GrayView
from .image_analysis import ImageError, _Histogram, _Magnitude
from .intensity import (
    IntensityMap,
    _SCALE_LIMIT,
    _byte_scale,
    _check_factor,
    _redistribute,
    _equalize_levels,
    equalize_clipped,
)


def _center(index: Int, step: Int, length: Int) -> UInt:
    # Twice the center in zero-based pixel coordinates. Both the first
    # and last pixel indices fit Int, so their sum fits UInt.
    var first = index * step
    return 2 * UInt(first) + UInt(min(step, length - first) - 1)


@fieldwise_init
struct _Interval(ImplicitlyCopyable):
    """The right-hand numerator grows by two per pixel between centers."""

    var first: Int
    var end: Int
    var gap: UInt
    var initial: UInt
    var stride: UInt

    @staticmethod
    def between(first: Int, left: UInt, right: UInt) -> Self:
        var end = Int(right // 2) + 1
        if left == right:
            return Self(first, end, 1, 0, 0)
        return Self(first, end, right - left, 2 * UInt(first) - left, 2)

    @staticmethod
    def last(first: Int, end: Int) -> Self:
        return Self(first, end, 1, 0, 0)


def _segment[
    width: Int
](
    row: ImmSpan[UInt8, _],
    dst: MutSpan[UInt8, _],
    band: _Interval,
    down: UInt,
    dy: UInt,
    tl: IntensityMap,
    tr: IntensityMap,
    bl: IntensityMap,
    br: IntensityMap,
):
    var area = _Magnitude(band.gap) * _Magnitude(dy)
    var first = band.first
    if area > _Magnitude(_SCALE_LIMIT):
        # The area is at most four times the entire pixel count. Use
        # exact widened arithmetic even when 255 times that exceeds UInt64.
        var v = _Magnitude(down)
        var u = _Magnitude(dy) - v
        for x in range(first, band.end):
            var key = row[x]
            var r = _Magnitude(band.initial + band.stride * UInt(x - first))
            var l = _Magnitude(band.gap) - r
            var a = _Magnitude(tl[key]) * u + _Magnitude(bl[key]) * v
            var b = _Magnitude(tr[key]) * u + _Magnitude(br[key]) * v
            dst[x] = UInt8((a * l + b * r) // area)
        return
    var dx = UInt32(band.gap)
    var v = UInt32(down)
    var u = UInt32(dy) - v
    var scale = _byte_scale[1](UInt64(area))
    var right = UInt32(band.initial)
    var step = UInt32(band.stride)
    comptime if width > 1:
        var offsets = iota[.uint32, width](0) * step
        while band.end - first >= width:
            # SAFETY: this full group remains inside the segment and its
            # packed output row. Every lookup index is an unsigned byte.
            var keys = (
                row.unsafe_ptr()
                .unsafe_load[width=width](first)
                .cast[DType.uint32]()
            )
            var a = tl._lookup(keys) * u + bl._lookup(keys) * v
            var b = tr._lookup(keys) * u + br._lookup(keys) * v
            var r = offsets + right
            var scaled = (a * (dx - r) + b * r).cast[DType.uint64]() * scale
            dst.unsafe_ptr().unsafe_store[width=width](
                first, (scaled >> 56).cast[DType.uint8]()
            )
            first += width
            right += step * UInt32(width)
    for x in range(first, band.end):
        var key = row[x]
        var a = UInt32(tl[key]) * u + UInt32(bl[key]) * v
        var b = UInt32(tr[key]) * u + UInt32(br[key]) * v
        dst[x] = UInt8((UInt64(a * (dx - right) + b * right) * scale) >> 56)
        right += step


def _strip[
    width: Int
](
    image: GrayView[_],
    dst: MutSpan[UInt8, _],
    step: Int,
    band: _Interval,
    top: List[IntensityMap],
    bottom: List[IntensityMap],
) __accesses(imm image.origin):
    var w = image.width()
    var down = band.initial
    for y in range(band.first, band.end):
        var row = image._row(y).as_imm()
        var outp = dst[y * w : (y + 1) * w]
        var first = 0
        var prev = _center(0, step, w)
        for j in range(len(top)):
            var center = _center(j, step, w)
            var across = _Interval.between(first, prev, center)
            var left = max(j - 1, 0)
            _segment[width](
                row,
                outp,
                across,
                down,
                band.gap,
                top[left],
                top[j],
                bottom[left],
                bottom[j],
            )
            first = across.end
            prev = center
        if first < w:
            var last = len(top) - 1
            _segment[width](
                row,
                outp,
                _Interval.last(first, w),
                down,
                band.gap,
                top[last],
                top[last],
                bottom[last],
                bottom[last],
            )
        down += band.stride


def _tile_row(
    image: GrayView[_],
    mut maps: List[IntensityMap],
    tw: Int,
    y: Int,
    h: Int,
    factor: Int,
) __accesses(imm image.origin):
    maps.clear()
    var x = 0
    while x < image.width():
        var w = min(tw, image.width() - x)
        var counts = _Histogram(fill=0)
        for k in range(y, y + h):
            var row = image._row(k).as_imm()
            for v in row[x : x + w]:
                counts[Int(v)] += 1
        _redistribute(counts, w * h, factor)
        maps.append(_equalize_levels(counts, w * h))
        x += w


def _constant(image: GrayView[_]) -> Bool __accesses(imm image.origin):
    var value = image._row(0).as_imm()[0]
    for y in range(image.height()):
        for v in image._row(y).as_imm():
            if v != value:
                return False
    return True


def equalize_adaptive[
    width: Int = 1
](
    image: GrayView[_], tile_width: Int, tile_height: Int, factor: Int
) raises ImageError -> List[UInt8] __accesses(imm image.origin):
    """Blend clipped tile maps at pixel centers, flooring only once.

    Require positive tile sizes, factor in 1...256 and a valid
    width (1, 2, 4, 8 or 16). Empty input yields no bytes. A single tile
    or constant input uses equalize_clipped. Borrow N pixels unchanged.
    Return a new packed list. For K tiles in C columns take O(N+K*256²)
    worst-case work and O(256*C) scratch. Reject unrepresentable map rows.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid adaptive width"
    if tile_width <= 0 or tile_height <= 0:
        raise ImageError.invalid_window()
    _check_factor(factor)
    var w = image.width()
    var h = image.height()
    if not w or not h:
        return List[UInt8]()
    if (w <= tile_width and h <= tile_height) or _constant(image):
        return equalize_clipped[width](image, factor)
    var cols = 1 + (w - 1) // tile_width
    if cols > Int.max // size_of[IntensityMap]():
        raise ImageError.output_too_large()
    var top = List[IntensityMap](capacity=cols)
    var bottom = List[IntensityMap](capacity=cols)
    var outp = List[UInt8](length=w * h, fill=0)
    var first = 0
    var prev = _center(0, tile_height, h)
    for k in range(1 + (h - 1) // tile_height):
        var y = k * tile_height
        _tile_row(image, bottom, tile_width, y, min(tile_height, h - y), factor)
        var center = _center(k, tile_height, h)
        var band = _Interval.between(first, prev, center)
        if k:
            _strip[width](image, Span(outp), tile_width, band, top, bottom)
        else:
            _strip[width](image, Span(outp), tile_width, band, bottom, bottom)
        top, bottom = bottom^, top^
        first = band.end
        prev = center
    if first < h:
        _strip[width](
            image, Span(outp), tile_width, _Interval.last(first, h), top, top
        )
    return outp^
