"""Borrow a schedule of field lengths and return consecutive byte ranges."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from .byte_split import ByteRange
from ._lane_mask import _lane_mask


union OffsetError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid length schedule. Negative reports the first offending index."""

    case empty()
    case negative(Int)
    case no_progress()


@fieldwise_init
struct _Offsets[wrap: Bool, partial: Bool, o: ImmOrigin](
    IterableOwned, Iterator, Movable
):
    comptime Element = ByteRange
    comptime IteratorOwnedType = Self
    var _sizes: ImmSpan[Int, Self.o]
    var _end: Int
    var _first: Int
    var _index: Int

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._first == self._end:
            return 0, {0}
        comptime if Self.wrap:
            return Int(Self.partial), None
        return Int(Self.partial), {len(self._sizes) - self._index}

    def __next__(mut self) raises StopIteration -> ByteRange:
        if self._first == self._end:
            raise StopIteration()
        var start = self._first
        var n = self._sizes[self._index]
        if n > self._end - start:
            comptime if Self.partial:
                n = self._end - start
            else:
                self._first = self._end
                raise StopIteration()
        var end = start + n
        self._first = end
        self._index += 1
        if self._index == len(self._sizes):
            comptime if Self.wrap:
                self._index = 0
            else:
                self._first = self._end
        return ByteRange(start, end)


def offset_tokens[
    o: ImmOrigin, //, width: Int = 1, wrap: Bool = True, partial: Bool = True
](
    data: ImmSpan[UInt8, _], lengths: ImmSpan[Int, o]
) raises OffsetError -> _Offsets[wrap, partial, o]:
    """Yield adjacent ranges until the input or length schedule ends.

    Repeat lengths only if wrap is true. Emit a short final field
    only if partial is true. A zero length emits an empty field while
    input remains. No field follows the end, even on empty input.
    Reject an empty schedule, the first negative length or a wrapping
    all-zero schedule, in that order. Validate even on empty input.

    Read only the input length. Borrow lengths unchanged for the
    iterator lifetime. Offsets index the original data. O(m+1) setup
    for m lengths, O(1) per pull, O(1) state and no allocation.
    Use width 1, 2, 4 or 8 for schedule validation.
    """
    comptime assert width in (1, 2, 4, 8), "invalid offset width"
    if not len(lengths):
        raise OffsetError.empty()
    var i = 0
    var positive = False
    comptime if width > 1:
        var p = lengths.unsafe_ptr()
        while i <= len(lengths) - width:
            # SAFETY: all lanes are initialized Int elements of lengths.
            var group = p.unsafe_load[width=width](i)
            var bad = _lane_mask(group.lt(0))
            if bad:
                raise OffsetError.negative(i + Int(count_trailing_zeros(bad)))
            positive |= group.gt(0).reduce_or()
            i += width
    while i < len(lengths):
        if lengths[i] < 0:
            raise OffsetError.negative(i)
        positive |= lengths[i] > 0
        i += 1
    if wrap and not positive:
        raise OffsetError.no_progress()
    return {lengths, len(data), 0, 0}
