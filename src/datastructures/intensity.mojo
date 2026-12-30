"""Owned byte intensity maps for borrowed raster views. See docs/intensity.md."""

from std.collections import Array
from .raster import GrayView
from .image_analysis import ImageError, _Histogram, _histogram, _Magnitude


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
