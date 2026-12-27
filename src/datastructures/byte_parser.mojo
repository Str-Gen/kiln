"""Typed, ordered parsers for byte spans. See docs/byte-parser.md."""
from std.collections import ImmSpan
from std.sys import simd_width_of
from .streaming import ByteSet
from .range_operations import first_mismatch
from .stable_partition import LanePredicate
from ._lane_search import _find_lane


comptime _WIDTH = min(64, simd_width_of[UInt8]())


def _check_width[width: Int]():
    comptime assert width in (1, 8, 16, 32, 64), "invalid byte parser width"


enum ByteParserError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid grammar, entry position or custom parser behavior."""

    case invalid_start
    case invalid_result
    case invalid_range
    case invalid_count
    case no_progress
    case invalid_limit
    case too_large


enum ParseExpectation(Equatable, ImplicitlyCopyable, Writable):
    """Category of the failed requirement. A match uses satisfied."""

    case satisfied
    case literal
    case byte_range
    case byte_set
    case end_of_input
    case custom


struct ByteParse(Boolable, Equatable, ImplicitlyCopyable, Writable):
    """A successful end offset or the byte position of a failed requirement."""

    var offset: Int
    var expected: ParseExpectation

    def __init__(
        out self,
        offset: Int,
        expected: ParseExpectation = ParseExpectation.satisfied,
    ):
        """Use byte offsets relative to the beginning of the input span."""
        self.offset = offset
        self.expected = expected

    def __bool__(self) -> Bool:
        """Return true for a successful parse, including an empty match."""
        return self.expected == ParseExpectation.satisfied

    def __eq__(self, other: Self) -> Bool:
        """Compare position and requirement."""
        return self.offset == other.offset and self.expected == other.expected

    def write_to(self, mut writer: Some[Writer]):
        """Write the requirement and byte offset."""
        writer.write(self.expected, " at ", self.offset)


trait ByteParser(Deinitable, Movable):
    """Implement one prefix attempt. No retained input or shared cursor."""

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Require 0 <= start <= len(data). Return an offset in start...len(data).

        Clients enter via parse_prefix, parse_next or parse_all. A mismatch
        is an ordinary result. Reserve errors for invalid usage or grammar.
        """
        ...


def parse_prefix[
    P: ByteParser
](
    parser: P, data: ImmSpan[UInt8, _], start: Int = 0
) raises ByteParserError -> ByteParse:
    """Attempt a prefix once, validating both entry and result positions."""
    if start < 0 or start > len(data):
        raise ByteParserError.invalid_start
    var result = parser.step(data, start)
    if result.offset < start or result.offset > len(data):
        raise ByteParserError.invalid_result
    return result


def parse_prefix[
    P: ByteParser
](
    parser: P, text: StringSpan, start: Int = 0
) raises ByteParserError -> ByteParse:
    """Attempt a prefix on the UTF-8 bytes of text."""
    return parse_prefix(parser, text.as_bytes(), start)


def parse_all[
    P: ByteParser
](
    parser: P, data: ImmSpan[UInt8, _], start: Int = 0
) raises ByteParserError -> ByteParse:
    """Require the selected prefix to consume the entire remaining input."""
    var result = parse_prefix(parser, data, start)
    if result and result.offset != len(data):
        return ByteParse(result.offset, ParseExpectation.end_of_input)
    return result


def parse_all[
    P: ByteParser
](
    parser: P, text: StringSpan, start: Int = 0
) raises ByteParserError -> ByteParse:
    """Match the entire UTF-8 byte suffix beginning at start."""
    return parse_all(parser, text.as_bytes(), start)


def parse_next[
    P: ByteParser
](
    mut cursor: Int, parser: P, data: ImmSpan[UInt8, _]
) raises ByteParserError -> ByteParse:
    """Advance the cursor only on success. A zero-length match may succeed."""
    var result = parse_prefix(parser, data, cursor)
    if result:
        cursor = result.offset
    return result


def parse_next[
    P: ByteParser
](
    mut cursor: Int, parser: P, text: StringSpan
) raises ByteParserError -> ByteParse:
    """Commit a successful prefix, measuring the cursor in UTF-8 bytes."""
    return parse_next(cursor, parser, text.as_bytes())


struct ByteLiteral[width: Int = _WIDTH](ByteParser, Copyable):
    """Match one exact owned pattern. Empty patterns always match."""

    var _bytes: List[UInt8]

    def __init__(out self, data: ImmSpan[UInt8, _]):
        """Copy the pattern once in O(n) time and storage."""
        _check_width[Self.width]()
        self._bytes = List[UInt8](capacity=len(data))
        self._bytes.extend(data)

    def __init__(out self, text: StringSpan):
        """Copy a UTF-8 byte pattern."""
        self = Self(text.as_bytes())

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Report the first differing or missing byte. O(1+matched bytes)."""
        if len(self._bytes) == 1:
            if start < len(data) and data[start] == self._bytes[0]:
                return ByteParse(start + 1)
            return ByteParse(start, ParseExpectation.literal)
        var end = start + min(len(self._bytes), len(data) - start)
        var miss = first_mismatch[Self.width](
            ImmSpan(self._bytes), data[start:end]
        )
        if miss:
            return ByteParse(start + miss.value(), ParseExpectation.literal)
        return ByteParse(end)


struct ByteBetween(ByteParser, Copyable, LanePredicate):
    """Match one byte in a closed interval in constant time."""

    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        """Test individual lanes for membership."""
        return x.ge(self._lo) & x.le(self._hi)

    var _lo: UInt8
    var _hi: UInt8

    def __init__(out self, lo: UInt8, hi: UInt8) raises ByteParserError:
        """Reject a reversed interval."""
        if hi < lo:
            raise ByteParserError.invalid_range
        self._lo = lo
        self._hi = hi

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Report a range mismatch at the first byte or end."""
        if start < len(data) and self._lo <= data[start] <= self._hi:
            return ByteParse(start + 1)
        return ByteParse(start, ParseExpectation.byte_range)


struct ByteClass(ByteParser, Copyable, LanePredicate):
    """Match one member of a fixed 256-bit set in constant time."""

    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        """Test individual lanes for membership."""
        comptime if width in (1, 8, 16, 32, 64):
            return self._set.matches[width](x)
        else:
            var result = SIMD[.bool, width](fill=False)
            comptime for i in range(width):
                result[i] = x[i] in self._set
            return result

    var _set: ByteSet

    def __init__(out self, members: ImmSpan[UInt8, _]):
        """Build the set once in linear time. Duplicates are harmless."""
        self._set = ByteSet(members)

    def __init__(out self, members: StringSpan):
        """Use individual UTF-8 bytes as members."""
        self = Self(members.as_bytes())

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Report a membership mismatch at the first byte or end."""
        if start < len(data) and data[start] in self._set:
            return ByteParse(start + 1)
        return ByteParse(start, ParseExpectation.byte_set)


@fieldwise_init
struct ThenBytes[A: ByteParser, B: ByteParser](ByteParser):
    """A sequence owning its two parsers."""

    var _left: Self.A
    var _right: Self.B

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Attempt the right parser only after a successful left prefix."""
        var first = parse_prefix(self._left, data, start)
        if not first:
            return first
        return parse_prefix(self._right, data, first.offset)


def byte_then[
    A: ByteParser, B: ByteParser
](var left: A, var right: B) -> ThenBytes[A, B]:
    """Require both parsers in order, committing both or neither."""
    return ThenBytes[A, B](left^, right^)


@fieldwise_init
struct FirstBytes[A: ByteParser, B: ByteParser](ByteParser):
    """An ordered choice owning its two parsers."""

    var _left: Self.A
    var _right: Self.B

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Keep the first success. Prefer the farthest failure, ties left."""
        var a = parse_prefix(self._left, data, start)
        if a:
            return a
        var b = parse_prefix(self._right, data, start)
        if b or b.offset > a.offset:
            return b
        return a


def byte_first[
    A: ByteParser, B: ByteParser
](var left: A, var right: B) -> FirstBytes[A, B]:
    """Try the right parser from the original start after a left mismatch."""
    return FirstBytes[A, B](left^, right^)


struct RepeatBytes[P: ByteParser, width: Int = _WIDTH](ByteParser):
    """Greedy repetition with inclusive limits and no backtracking."""

    var _child: Self.P
    var _lo: Int
    var _hi: Int

    def __init__(
        out self, var child: Self.P, minimum: Int, maximum: Int
    ) raises ByteParserError:
        """Require nonnegative ordered bounds."""
        _check_width[Self.width]()
        if minimum < 0 or maximum < minimum:
            raise ByteParserError.invalid_count
        self._child = child^
        self._lo = minimum
        self._hi = maximum

    def step(
        self, data: ImmSpan[UInt8, _], start: Int
    ) raises ByteParserError -> ByteParse:
        """Charge one call per attempt. Reject every empty child success."""
        # A simple one-byte rule has neither side effects nor an
        # empty success. Find its first failed lane in a bounded span.
        comptime if Self.P == ByteBetween or Self.P == ByteClass:
            var size = min(len(data) - start, self._hi)
            var run = data[start : start + size]
            comptime if Self.P == ByteBetween:
                var count = _find_lane[Self.width, False](
                    run, rebind[ByteBetween](self._child)
                )
                if count < self._lo:
                    return ByteParse(start + count, ParseExpectation.byte_range)
                return ByteParse(start + count)
            else:
                var count = _find_lane[Self.width, False](
                    run, rebind[ByteClass](self._child)
                )
                if count < self._lo:
                    return ByteParse(start + count, ParseExpectation.byte_set)
                return ByteParse(start + count)
        var pos = start
        var count = 0
        while count < self._hi:
            var item = parse_prefix(self._child, data, pos)
            if not item:
                if count < self._lo:
                    return item
                break
            if item.offset == pos:
                raise ByteParserError.no_progress
            pos = item.offset
            count += 1
        return ByteParse(pos)


def byte_repeat[
    P: ByteParser, //, width: Int = _WIDTH
](
    var parser: P, *, minimum: Int = 0, maximum: Int = Int.max
) raises ByteParserError -> RepeatBytes[P, width]:
    """Collect a run of nonempty matches up to maximum, requiring minimum."""
    return RepeatBytes[P, width](parser^, minimum, maximum)
