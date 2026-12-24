"""Byte splits that retain no input borrow."""
from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from .ascii_trim import ASCIIWhitespace, BytePredicate
from ._lane_mask import _lane_mask


@fieldwise_init
struct ByteRange(Equatable, ImplicitlyCopyable, Sized, Writable):
    """Owned half-open byte offsets. Use 0 <= start <= stop <= input length."""

    var start: Int
    var stop: Int

    def __len__(self) -> Int:
        """Return stop - start in constant time."""
        return self.stop - self.start

    def __eq__(self, other: Self) -> Bool:
        """Compare both offsets in constant time."""
        return self.start == other.start and self.stop == other.stop

    def write_to(self, mut writer: Some[Writer]):
        """Write a half-open range using bounded work."""
        writer.write("[", self.start, ", ", self.stop, ")")


@inline(.always)
def _separators[
    width: Int, custom: Bool, P: BytePredicate
](x: SIMD[.uint8, width], delimiter: UInt8) -> SIMD[.bool, width]:
    comptime if custom:
        return P.matches[width](x)
    else:
        return x.eq(delimiter)


def _split[
    width: Int, compress: Bool, custom: Bool, P: BytePredicate
](data: ImmSpan[UInt8, _], delimiter: UInt8) -> List[ByteRange]:
    comptime assert width in (
        1,
        8,
        16,
        32,
        64,
    ), "split width must be 1, 8, 16, 32 or 64"
    var fields = List[ByteRange]()
    var start = 0
    var i = 0
    comptime if width > 1:
        var src = data.unsafe_ptr()
        while i <= len(data) - width:
            # SAFETY: [i,i+width) fits in data, with byte alignment.
            var group = src.unsafe_load[width=width](i)
            var bits = _lane_mask(
                _separators[width, custom, P](group, delimiter)
            )
            comptime if compress:
                # Match runs by pairing their first and last set bits.
                var first = bits & ~(bits << 1)
                var last = bits & ~(bits >> 1)
                while first:
                    var pos = i + Int(count_trailing_zeros(first))
                    # Suppress the continuation of a run from the prior block.
                    if pos != start or not pos:
                        fields.append(ByteRange(start, pos))
                    start = i + Int(count_trailing_zeros(last)) + 1
                    first &= first - 1
                    last &= last - 1
            else:
                while bits:
                    var pos = i + Int(count_trailing_zeros(bits))
                    fields.append(ByteRange(start, pos))
                    start = pos + 1
                    bits &= bits - 1
            i += width
    while i < len(data):
        if _separators[1, custom, P](data[i], delimiter):
            if not compress or i != start or not i:
                fields.append(ByteRange(start, i))
            start = i + 1
        i += 1
    fields.append(ByteRange(start, len(data)))
    return fields^


def split_bytes[
    width: Int = 1, compress: Bool = False
](data: ImmSpan[UInt8, _], delimiter: UInt8) -> List[ByteRange]:
    """Return owned byte ranges separated by delimiter.

    Keep both edge empties. Empty input yields one empty range. If
    compress is true, treat each maximal delimiter run as one delimiter.
    Borrow without mutation. Ranges index the original contents and
    retain no reference. O(n + fields) time, O(fields) output storage
    and O(1) scratch with width 1, 8, 16, 32 or 64.
    """
    return _split[width, compress, False, ASCIIWhitespace](data, delimiter)


def split_bytes_if[
    width: Int = 1, compress: Bool = False, P: BytePredicate = ASCIIWhitespace
](data: ImmSpan[UInt8, _]) -> List[ByteRange]:
    """As split_bytes with a pure per-byte separator predicate.

    Use the six ASCII whitespace bytes by default. Compression combines
    adjacent matches even if the bytes differ. Preserve edge empties and
    return one empty range on empty input. Borrow without mutation and
    return owned offsets. O(n + fields) time, O(fields) output and O(1)
    scratch at fixed width and constant predicate cost.
    """
    return _split[width, compress, True, P](data, 0)
