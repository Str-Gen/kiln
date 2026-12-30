"""Owned byte intensity maps for borrowed raster views. See docs/intensity.md."""

from std.collections import Array, ImmSpan
from .raster import GrayView
from .color import ColorView, _Pixels, _width
from .image_analysis import (
    ImageError,
    _Histogram,
    _histogram,
    _histogram_total,
    _Magnitude,
)


struct IntensityMap(Copyable, Movable):
    """A reusable map of all 256 input levels, independent of the source."""

    # Widen cells to allow direct 32-bit gathers on both x86 targets.
    var _levels: Array[UInt32, 256]

    def __init__(out self):
        """Create the identity in O(256) time and space."""
        self._levels = Array[UInt32, 256](fill=0)
        for i in range(256):
            self._levels[i] = UInt32(i)

    def __getitem__(self, value: UInt8) -> UInt8:
        """Map one byte in O(1) time without borrowing the result."""
        return UInt8(self._levels[Int(value)])

    @inline(.always)
    def _lookup[
        width: Int
    ](self, values: SIMD[.uint32, width]) -> SIMD[.uint32, width]:
        # SAFETY: Only zero-extended bytes can enter this private operation.
        return self._levels.unsafe_ptr().unsafe_gather[width=width](
            values.cast[DType.int32]()
        )

    def apply[
        width: Int = 1
    ](self, image: GrayView[_]) -> List[UInt8] __accesses(imm image.origin):
        """Map N pixels in logical order into a fresh packed list.

        Borrow the input unchanged. Empty views yield no bytes. Use a
        positive power of two for width, with one for scalar. O(1+N)
        work and O(1) scratch at fixed width, excluding the result.
        """
        comptime assert (
            width > 0 and (width & (width - 1)) == 0
        ), "width must be a positive power of two"
        var n = image.width() * image.height()
        var outp = List[UInt8](length=n, fill=0)
        if not n:
            return outp^
        var base = 0
        for y in range(image.height()):
            var row = image._row(y).as_imm()
            var first = 0
            comptime if width > 1:
                first = len(row) - len(row) % width
                for i in range(0, first, width):
                    # SAFETY: Each complete group stays in its own row
                    # in both buffers. Byte alignment suffices.
                    var v = row.unsafe_ptr().unsafe_load[width=width](i)
                    var mapped = self._lookup(v.cast[DType.uint32]())
                    outp.unsafe_ptr().unsafe_store[width=width](
                        base + i, mapped.cast[DType.uint8]()
                    )
            for i in range(first, len(row)):
                outp[base + i] = self[row[i]]
            base += len(row)
        return outp^


def _next_bin(counts: _Histogram, start: Int) -> Int:
    var i = start
    while i < 256 and not counts[i]:
        i += 1
    return i


def _match_levels(a: _Histogram, n: Int, b: _Histogram, m: Int) -> IntensityMap:
    # Both distributions are nonempty. Advance the reference only
    # after crossing the exact midpoint between two occupied levels.
    var levels = IntensityMap()
    var j = _next_bin(b, 0)
    var candidate = _next_bin(b, j + 1)
    var total = _Magnitude(b[j])
    var seen = 0
    for i in range(256):
        seen += a[i]
        var twice = _Magnitude(seen) * _Magnitude(m) * 2
        while candidate < 256:
            var more = total + _Magnitude(b[candidate])
            if twice <= (total + more) * _Magnitude(n):
                break
            j = candidate
            total = more
            candidate = _next_bin(b, j + 1)
        levels._levels[i] = UInt32(j)
    return levels^


def histogram_match_map(
    source: GrayView[_], reference: GrayView[_]
) raises ImageError -> IntensityMap __accesses(
    imm source.origin, imm reference.origin
):
    """Map each source CDF to the nearest occupied reference CDF.

    Prefer a lower reference intensity on ties. An empty source gives
    identity. Otherwise an empty reference raises invalid_histogram.
    Borrow N and M pixels unchanged. O(N+M+256) work and O(256) space.
    """
    var n = source.width() * source.height()
    if not n:
        return IntensityMap()
    var m = reference.width() * reference.height()
    if not m:
        raise ImageError.invalid_histogram()
    return _match_levels(_histogram(source), n, _histogram(reference), m)


def match_histogram[
    width: Int = 1
](source: GrayView[_], reference: GrayView[_]) raises ImageError -> List[
    UInt8
] __accesses(imm source.origin, imm reference.origin):
    """Build and apply histogram_match_map in O(N+M+256) time.

    Borrow both views unchanged. Return N packed bytes and use O(256)
    scratch at fixed power-of-two width. Empty source yields an empty
    list. A nonempty source requires a nonempty reference.
    """
    return histogram_match_map(source, reference).apply[width](source)


def _rgb_counts(
    image: ColorView[_],
) -> Array[_Histogram, 3] __accesses(imm image.origin):
    var counts = Array[_Histogram, 3](fill=_Histogram(fill=0))
    var step = image.order().channels()
    var red = 2 if image.order()._blue_first() else 0
    var blue = 2 - red
    for y in range(image.height()):
        var row = image._bytes._row(y).as_imm()
        for x in range(image.width()):
            var p = x * step
            counts[0][Int(row[p + red])] += 1
            counts[1][Int(row[p + 1])] += 1
            counts[2][Int(row[p + blue])] += 1
    return counts^


def match_color_histogram[
    width: Int = 1
](source: ColorView[_], reference: ColorView[_]) raises ImageError -> List[
    UInt8
] __accesses(imm source.origin, imm reference.origin):
    """Match straight RGB independently, preserving source layout and alpha.

    Use the occupied-bin rule and empty handling of histogram_match_map.
    Include transparent pixels, ignoring reference alpha. Borrow N and M
    pixels unchanged and return packed bytes in source row order. O(N+M+256)
    work and O(256) extra space at widths 1, 2, 4, 8 and 16.
    """
    _width[width]()
    var n = source.width() * source.height()
    if not n:
        return List[UInt8]()
    var m = reference.width() * reference.height()
    if not m:
        raise ImageError.invalid_histogram()
    var a = _rgb_counts(source)
    var b = _rgb_counts(reference)
    var red = _match_levels(a[0], n, b[0], m)
    var green = _match_levels(a[1], n, b[1], m)
    var blue = _match_levels(a[2], n, b[2], m)
    var order = source.order()
    var step = order.channels()
    var r = 2 if order._blue_first() else 0
    var outp = List[UInt8](length=n * step, fill=0)
    for y in range(source.height()):
        var row = source._bytes._row(y).as_imm()
        var base = y * source.width()
        var x = 0
        comptime if width > 1:
            while source.width() - x >= width:
                # The row and packed destination both contain a whole group.
                var v = _Pixels[width].load(row, x, order)
                v.r = red._lookup(v.r)
                v.g = green._lookup(v.g)
                v.b = blue._lookup(v.b)
                v.store(Span(outp), base + x, order)
                x += width
        for i in range(x, source.width()):
            var p = i * step
            var q = (base + i) * step
            outp[q + r] = red[row[p + r]]
            outp[q + 1] = green[row[p + 1]]
            outp[q + (2 - r)] = blue[row[p + (2 - r)]]
            if step == 4:
                outp[q + 3] = row[p + 3]
    return outp^


def _check_factor(factor: Int) raises ImageError:
    if factor < 1 or factor > 256:
        raise ImageError.invalid_histogram()


def _redistribute(mut counts: _Histogram, n: Int, factor: Int):
    if factor == 256:
        return
    # ceil(n*factor/256) fits even if the intermediate product would not.
    var cap = (n // 256) * factor + ((n % 256) * factor + 255) // 256
    var excess = 0
    var free = 0
    for i in range(256):
        if counts[i] < cap:
            free += 1
        else:
            excess += counts[i] - cap
            counts[i] = cap
    while excess:
        # Positive excess implies at least one free slot since 256*cap >= n.
        var rounds = excess // free
        if not rounds:
            # Place one count at each midpoint quantile of the free bins.
            # Strict comparison puts exact boundary ties on the right.
            var error = 0
            for i in range(256):
                if counts[i] < cap:
                    error += 2 * excess
                    if error > free:
                        counts[i] += 1
                        error -= 2 * free
            return
        for i in range(256):
            if counts[i] < cap:
                var add = min(rounds, cap - counts[i])
                counts[i] += add
                excess -= add
                free -= Int(counts[i] == cap)


def clipped_histogram(
    counts: ImmSpan[Int, _], factor: Int
) raises ImageError -> Array[Int, 256]:
    """Return counts capped at ceil(sum*factor/256), retaining total mass.

    Require 256 nonnegative counts, sum fitting Int and factor in 1...256.
    Otherwise raise invalid_histogram. Zero total gives all zeros. Distribute
    excess evenly in whole rounds before placing the remainder at midpoint
    ranks. O(256²) worst-case work and O(1) scratch beyond the owned table.
    """
    _check_factor(factor)
    var n = _histogram_total(counts)
    var result = _Histogram(fill=0)
    for i in range(256):
        result[i] = counts[i]
    _redistribute(result, n, factor)
    return result^


comptime _SCALE_LIMIT = 1 << 24


def _byte_scale[weight: Int](denom: UInt64) -> UInt64:
    # ceil(weight*2^56/d). For x*weight <= 255*d and d <= 2^24,
    # x/2^56 < 1/d. Rounding up cannot cross a quotient boundary.
    # x*scale <= 255*2^56 + 255*2^24 < 2^64.
    return ((UInt64(weight) << 56) - 1) // denom + 1


def _equalize_levels(counts: _Histogram, n: Int) -> IntensityMap:
    var levels = IntensityMap()
    var total = 0
    if n <= _SCALE_LIMIT:
        var scale = _byte_scale[255](UInt64(n))
        for i in range(256):
            total += counts[i]
            levels._levels[i] = UInt32((UInt64(total) * scale) >> 56)
    else:
        for i in range(256):
            total += counts[i]
            levels._levels[i] = UInt32(
                (_Magnitude(total) * 255) // _Magnitude(n)
            )
    return levels^


def clipped_histogram_map(
    image: GrayView[_], factor: Int
) raises ImageError -> IntensityMap __accesses(imm image.origin):
    """Own a floor(255*cumulative/N) map after integer redistribution.

    Borrow N pixels unchanged. Require factor in 1...256 even on empty input,
    which gives identity. Use 256 to disable clipping. O(N+256²) worst-case
    work and O(256) space. See clipped_histogram for the count rule.
    """
    _check_factor(factor)
    var n = image.width() * image.height()
    if not n:
        return IntensityMap()
    var counts = _histogram(image)
    _redistribute(counts, n, factor)
    return _equalize_levels(counts, n)


def equalize_clipped[
    width: Int = 1
](image: GrayView[_], factor: Int) raises ImageError -> List[UInt8] __accesses(
    imm image.origin
):
    """Apply clipped_histogram_map to a borrowed image without mutation.

    Require a factor in 1...256 and positive power-of-two width. Return N
    owned packed bytes, empty for either empty axis. O(N+256²) worst-case
    work with O(256) extra space at fixed width.
    """
    return clipped_histogram_map(image, factor).apply[width](image)
