"""Grayscale analysis. See docs/image-analysis.md."""

from std.collections import Array, ImmSpan, MutSpan
from std.sys import size_of
from .raster import GrayView


comptime _Magnitude = SIMD[DType.uint128, 1]
comptime _Histogram = Array[Int, 256]


def _histogram(image: GrayView[_]) -> _Histogram:
    var counts = _Histogram(fill=0)
    if image.width():
        for row in image.rows():
            for value in row:
                counts[Int(value)] += 1
    return counts^


def equalize_histogram(image: GrayView[_]) -> List[UInt8]:
    """Return floor(255*cumulative_count/N) per byte, including ties.

    Borrow N pixels without mutation. Return a new packed list, empty
    on either empty axis. Constant images yield 255. O(N+256) work
    and O(256) extra space beyond the output.
    """
    var n = image.width() * image.height()
    if not n:
        return List[UInt8]()
    var counts = _histogram(image)
    var mapping = Array[UInt8, 256](fill=0)
    var cumulative = 0
    for i in range(256):
        cumulative += counts[i]
        mapping[i] = UInt8((_Magnitude(cumulative) * 255) // _Magnitude(n))
    var result = List[UInt8](capacity=n)
    for row in image.rows():
        for value in row:
            result.append(mapping[Int(value)])
    return result^


union ImageError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte-image analysis input."""

    case invalid_histogram()
    case invalid_window()
    case output_too_large()


def _moment(
    total: _Magnitude, weight: _Magnitude
) -> Tuple[_Magnitude, _Magnitude]:
    # Divide total² by weight without forming the potentially 142-bit square.
    # Write total=q*weight+r. Then total²/weight=q*(total+r)+r²/weight.
    var q = total // weight
    var r = total % weight
    var square = r * r
    return (q * (total + r) + square // weight, square % weight)


struct _SplitScore(ImplicitlyCopyable):
    """Whole part plus a proper fraction for the sum of class moments."""

    var whole: _Magnitude
    var numerator: _Magnitude
    var denominator: _Magnitude

    def __init__(
        out self,
        left_sum: _Magnitude,
        right_sum: _Magnitude,
        left: Int,
        right: Int,
    ):
        var a = _Magnitude(left)
        var b = _Magnitude(right)
        var (x, u) = _moment(left_sum, a)
        var (y, v) = _moment(right_sum, b)
        var numerator = u * b + v * a
        var denominator = a * b
        var whole = x + y
        if numerator >= denominator:
            numerator -= denominator
            whole += 1
        self.whole = whole
        self.numerator = numerator
        self.denominator = denominator

    def exceeds(self, other: Self) -> Bool:
        if self.whole != other.whole:
            return self.whole > other.whole
        var a = self.numerator
        var b = self.denominator
        var c = other.numerator
        var d = other.denominator
        # Compare quotients. Inverting unequal nonzero remainders with
        # the same integer part reverses the order at each step.
        var reverse = False
        while True:
            var x = a // b
            var y = c // d
            if x != y:
                return (x > y) != reverse
            var u = a % b
            var v = c % d
            if u == 0 or v == 0:
                return u != v and ((u > v) != reverse)
            a = b
            b = u
            c = d
            d = v
            reverse = not reverse


def _best_split(counts: ImmSpan[Int, _], n: Int) -> Optional[UInt8]:
    var total = _Magnitude(0)
    for i in range(256):
        total += _Magnitude(i) * _Magnitude(counts[i])
    var left_sum = _Magnitude(0)
    var left = 0
    var best = Optional[_SplitScore]()
    var cut = Optional[UInt8]()
    for i in range(255):
        if not counts[i]:
            continue
        left += counts[i]
        if left == n:
            break
        left_sum += _Magnitude(i) * _Magnitude(counts[i])
        var score = _SplitScore(left_sum, total - left_sum, left, n - left)
        if not best or score.exceeds(best.value()):
            best = score
            cut = UInt8(i)
    return cut


def otsu_from_histogram(
    counts: ImmSpan[Int, _],
) raises ImageError -> Optional[UInt8]:
    """Choose the earliest maximum between-class variance exactly.

    Borrow 256 nonnegative counts with representable Int sum. Return
    no cut when fewer than two bins are occupied. O(256) time with
    fixed-size words and constant scratch. Keep counts unchanged.
    """
    if len(counts) != 256:
        raise ImageError.invalid_histogram()
    var total = 0
    for value in counts:
        if value < 0 or value > Int.max - total:
            raise ImageError.invalid_histogram()
        total += value
    return _best_split(counts, total)


def otsu_threshold(image: GrayView[_]) -> Optional[UInt8]:
    """Choose the smallest Otsu cut with two nonempty classes.

    Empty and constant images have no such cut. Borrow N pixels
    unchanged. O(N+256) time and O(256) working storage.
    """
    var counts = _histogram(image)
    return _best_split(Span(counts), image.width() * image.height())


def binary_threshold[
    width: Int = 1
](image: GrayView[_], cut: UInt8) -> List[UInt8]:
    """Return 255 above cut and 0 otherwise, in packed row order.

    Borrow N pixels without mutation. Return no values on empty input.
    Width one is scalar. Other widths must be positive powers of two.
    O(1+N) work and O(1) scratch at fixed width beyond N output bytes.
    """
    comptime assert (
        width > 0 and (width & (width - 1)) == 0
    ), "binary_threshold width must be a positive power of two"
    var n = image.width() * image.height()
    var result = List[UInt8](length=n, fill=0)
    if not n:
        return result^
    var base = 0
    for row in image.rows():
        var first = 0
        comptime if width > 1:
            var end = len(row) - len(row) % width
            comptime Block = SIMD[.uint8, width]
            var cuts = Block(cut)
            for i in range(0, end, width):
                # SAFETY: Each block lies within this contiguous row and
                # the matching disjoint output row. Byte alignment suffices.
                var values = row.unsafe_ptr().unsafe_load[width=width](i)
                var mask = values.gt(cuts).select(Block(255), Block(0))
                result.unsafe_ptr().unsafe_store[width=width](base + i, mask)
            first = end
        for i in range(first, len(row)):
            result[base + i] = UInt8(255 if row[i] > cut else 0)
        base += len(row)
    return result^


def _extreme_line[
    maximum: Bool
](
    src: ImmSpan[UInt8, _],
    dst: MutSpan[UInt8, _],
    n: Int,
    step: Int,
    width: Int,
    mut queue: List[Int],
):
    # Reuse the same n index slots across lines. Both clipped boundaries
    # move only forward. Each input enters the active queue at most once.
    var before = width // 2
    var after = width - 1 - before
    var head = 0
    var end = 0
    var unseen = 0
    for i in range(n):
        var first = i - min(before, i)
        var last = i + min(after, n - 1 - i)
        while head < end and queue[head] < first:
            head += 1
        while unseen <= last:
            var x = src[unseen * step]
            while head < end:
                var other = src[queue[end - 1] * step]
                comptime if maximum:
                    if other >= x:
                        break
                else:
                    if other <= x:
                        break
                end -= 1
            queue[end] = unseen
            end += 1
            unseen += 1
        dst[i * step] = src[queue[head] * step]


def _rect_extreme[
    maximum: Bool
](image: GrayView[_], width: Int, height: Int) raises ImageError -> List[UInt8]:
    if width <= 0 or height <= 0:
        raise ImageError.invalid_window()
    var w = image.width()
    var h = image.height()
    if not w or not h:
        return List[UInt8]()
    if max(w, h) > Int.max // size_of[Int]():
        raise ImageError.output_too_large()
    var indices = List[Int](length=max(w, h), fill=0)
    var temp = List[UInt8](length=w * h, fill=0)
    var result = List[UInt8](length=w * h, fill=0)
    for y in range(h):
        _extreme_line[maximum](
            image._row(y), temp[y * w : (y + 1) * w], w, 1, width, indices
        )
    for x in range(w):
        _extreme_line[maximum](temp[x:], result[x:], h, w, height, indices)
    return result^


def gray_erosion(
    image: GrayView[_], width: Int, height: Int
) raises ImageError -> List[UInt8]:
    """Return clipped minima in a fresh packed rectangle, empty axes allowed.

    Use positive window sizes k extending k//2 left or up and the rest
    right or down. Borrow unchanged. For N pixels require representable
    index scratch. O(N+1) total work and space independent of kernel size.
    """
    return _rect_extreme[False](image, width, height)


def gray_dilation(
    image: GrayView[_], width: Int, height: Int
) raises ImageError -> List[UInt8]:
    """Return clipped maxima in a fresh packed rectangle, empty axes allowed.

    Use positive window sizes k extending k//2 left or up and the rest
    right or down. Borrow unchanged. For N pixels require representable
    index scratch. O(N+1) total work and space independent of kernel size.
    """
    return _rect_extreme[True](image, width, height)
