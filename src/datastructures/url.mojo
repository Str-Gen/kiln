"""URI byte components. See docs/url.md."""

from std.collections import Array, ImmSpan
from ._ascii_digits import _digits
from std.bit import count_trailing_zeros, pop_count
from std.builtin.globals import global_constant
from ._lane_mask import _lane_mask


union URLError(Equatable, ImplicitlyCopyable, Writable):
    """Syntax offsets in the original input or alphabet, and edit errors."""

    case invalid_alphabet(Int)
    case invalid_character(Int)
    case invalid_scheme(Int)
    case invalid_literal(Int)
    case invalid_port(Int)
    case invalid_escape(Int)
    case incomplete_escape(Int)
    case length_overflow()
    case invalid_index(Int)
    case ambiguous_query()


def _hex_digit(c: UInt8, at: Int) raises URLError -> UInt8:
    var digit = _digits[1](c)
    if digit >= 16:
        raise URLError.invalid_escape(at)
    return digit


def _escape(data: ImmSpan[UInt8, _], i: Int) raises URLError -> UInt8:
    # i names a percent sign. Check the first digit before the second.
    if len(data) - i < 2:
        raise URLError.incomplete_escape(i)
    var high = _hex_digit(data[i + 1], i + 1)
    if len(data) - i < 3:
        raise URLError.incomplete_escape(i)
    return (high << 4) | _hex_digit(data[i + 2], i + 2)


def percent_encode(
    data: ImmSpan[UInt8, _],
    *,
    allowed: StringSpan = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~",
) raises URLError -> List[UInt8]:
    """Encode arbitrary bytes, leaving only selected visible ASCII literal.

    Default to URI unreserved characters. Repeated entries are fine.
    Reject percent and bytes outside 33…126 even for empty data, then
    check output length fits Int. Each other byte becomes %HH, uppercase.
    No form encoding. Own the result, empty for empty input. Borrow inputs
    without mutation or retention. O(n+a+1) time for n bytes and alphabet
    length a, O(1) scratch and n to 3n output bytes. No partial result.
    """
    var safe = Array[Bool, 128](fill=False)
    var alphabet = allowed.as_bytes()
    for i in range(len(alphabet)):
        var c = alphabet[i]
        if c < 33 or c > 126 or c == 37:
            raise URLError.invalid_alphabet(i)
        safe[Int(c)] = True
    var size = len(data)
    for c in data:
        if c >= 128 or not safe[Int(c)]:
            if size > Int.max - 2:
                raise URLError.length_overflow()
            size += 2
    var digits = StringSpan("0123456789ABCDEF").as_bytes()
    var result = List[UInt8](capacity=size)
    for c in data:
        if c < 128 and safe[Int(c)]:
            result.append(c)
        else:
            result.append(37)
            result.append(digits[Int(c >> 4)])
            result.append(digits[Int(c & 15)])
    return result^


def percent_decode(data: ImmSpan[UInt8, _]) raises URLError -> List[UInt8]:
    """Decode %HH exactly once. Preserve all literal bytes including plus.

    Accept either hex case, arbitrary binary data and empty input. Report
    the first non-hex digit or the original percent on truncation. No
    partial result. Borrow without retention or mutation. O(n+1) time,
    O(1) scratch and up to n bytes of owned output capacity.
    """
    var result = List[UInt8](capacity=len(data))
    var i = 0
    while i < len(data):
        if data[i] == 37:
            result.append(_escape(data, i))
            i += 3
        else:
            result.append(data[i])
            i += 1
    return result^


def _alpha(c: UInt8) -> Bool:
    var letter = c | 32
    return 97 <= letter and letter <= 122


def _digit(c: UInt8) -> Bool:
    return 48 <= c and c <= 57


def _unreserved(c: UInt8) -> Bool:
    return _alpha(c) or _digit(c) or c == 45 or c == 46 or c == 95 or c == 126


def _sub_delim(c: UInt8) -> Bool:
    # Exclamation, dollar, ampersand, apostrophe through comma, semicolon, equals.
    return c == 33 or c == 36 or (38 <= c and c <= 44) or c == 59 or c == 61


def _pchar(c: UInt8) -> Bool:
    return _unreserved(c) or _sub_delim(c) or c == 58 or c == 64


def _literal_table[query: Bool]() -> Array[Bool, 256]:
    var allowed = Array[Bool, 256](fill=False)
    for i in range(128):
        var c = UInt8(i)
        allowed[i] = _pchar(c) or c == 47 or (query and c == 63)
    return allowed^


def _scan_url[
    width: Int, query: Bool, delimiter: Int
](
    data: ImmSpan[UInt8, _], start: Int, end: Int, var count: Int = 0
) raises URLError -> Int:
    # Validate exactly the C22–C24 component alphabet. The first
    # exceptional lane is checked by the scalar path, including an
    # escape whose two hex digits cross the group boundary.
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid URI scan width"
    comptime table = _literal_table[query]()
    ref literal = global_constant[table]()
    var i = start
    while i < end:
        comptime if width > 1:
            if i <= end - width:
                # SAFETY: [i,i+width) fits entirely inside this field.
                var c = data.unsafe_ptr().unsafe_load[width=width](i)
                # Visible ASCII runs from dollar to semicolon, at sign
                # to Z and a to z. Check percent escapes separately.
                var valid = (
                    c.eq(33)
                    | (c - 36).lt(24)
                    | c.eq(61)
                    | (c - 64).lt(27)
                    | c.eq(95)
                    | (c - 97).lt(26)
                    | c.eq(126)
                )
                comptime if query:
                    valid |= c.eq(63)
                var bad = _lane_mask(~valid)
                var percent = _lane_mask(c.eq(37))
                if percent:
                    var hexes = _lane_mask(_digits[width](c).lt(16))
                    bad |= percent & ~((hexes >> 1) & (hexes >> 2))
                var advance = Int(count_trailing_zeros(bad)) if bad else width
                comptime if delimiter:
                    var separators = _lane_mask(c.eq(UInt8(delimiter)))
                    if bad:
                        separators &= (bad & (UInt64(0) - bad)) - 1
                    var extra = Int(pop_count(separators))
                    if extra > Int.max - count:
                        raise URLError.length_overflow()
                    count += extra
                i += advance
                if not bad:
                    continue
        var c = data[i]
        if c == 37:
            _ = _escape(data[:end], i)
            i += 3
            continue
        if not literal[Int(c)]:
            raise URLError.invalid_character(i)
        comptime if delimiter:
            if c == UInt8(delimiter):
                if count == Int.max:
                    raise URLError.length_overflow()
                count += 1
        i += 1
    return count


@fieldwise_init
struct QueryPair[origin: ImmOrigin](ImplicitlyCopyable):
    """Borrow encoded key and value from the input. O(1) construction and copy.

    Half-open offsets cover the full pair excluding separators. A missing
    value has an empty span and has_value=False. Neither span is decoded.
    """

    var key: ImmSpan[UInt8, Self.origin]
    var value: ImmSpan[UInt8, Self.origin]
    var has_value: Bool
    var start: Int
    var end: Int


struct QueryPairs[origin: ImmOrigin, width: Int = 1](
    ImplicitlyCopyable, Iterable, Iterator, Sized
):
    """Validate and iterate over a borrowed URI query in original order.

    Validation accepts byte widths 1 (default), 2, 4, 8, 16, 32 and 64.

    Supply query bytes without a leading delimiter. A question mark in
    the input is data. Empty input yields no pairs. Otherwise each literal
    ampersand separates two fields, including empty fields. The first
    literal equals sign separates name and value. Plus is always literal.
    The input must outlive the view and all pairs. O(1) auxiliary space.
    """

    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = Self
    comptime Element = QueryPair[Self.origin]

    var _data: ImmSpan[UInt8, Self.origin]
    var _at: Int
    var _remaining: Int

    def __init__(out self, data: ImmSpan[UInt8, Self.origin]) raises URLError:
        """Check URI query grammar and count fields in O(n+1) before yielding.

        Require pchar, slash, question mark or complete percent escapes.
        Reject malformed bytes and counts exceeding Int without publication.
        """
        var count = 1 if len(data) else 0
        count = _scan_url[Self.width, True, 38](data, 0, len(data), count)
        self._data = data
        self._at = 0
        self._remaining = count

    def __len__(self) -> Int:
        """Remaining pair count in O(1)."""
        return self._remaining

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Copy the current position in O(1). Advancing the copy is independent.
        """
        return self.copy()

    def __next__(mut self) raises StopIteration -> Self.Element:
        """Advance one field in O(field bytes + 1), or raise at exhaustion."""
        if not self._remaining:
            raise StopIteration()
        var start = self._at
        var end = start
        var equals = -1
        while end < len(self._data) and self._data[end] != 38:
            if self._data[end] == 61 and equals < 0:
                equals = end
            end += 1
        self._remaining -= 1
        self._at = end + 1 if end < len(self._data) else end
        var key_end = equals if equals >= 0 else end
        var value_start = equals + 1 if equals >= 0 else end
        return Self.Element(
            self._data[start:key_end],
            self._data[value_start:end],
            equals >= 0,
            start,
            end,
        )


@fieldwise_init
struct PathSegment[origin: ImmOrigin](ImplicitlyCopyable):
    """Borrowed encoded bytes and their half-open range within the path.

    Copying this descriptor takes O(1). The input must outlive the segment.
    """

    var encoded: ImmSpan[UInt8, Self.origin]
    var start: Int
    var end: Int


struct PathSegments[origin: ImmOrigin, width: Int = 1](
    ImplicitlyCopyable, Iterable, Iterator, Sized
):
    """Validate a URI path and borrow its segments without decoding.

    Validation accepts byte widths 1 (default), 2, 4, 8, 16, 32 and 64.

    Empty and root-only paths have no segments. Otherwise, skip one leading
    slash, then split on literal slashes preserving empty and dot segments.
    The input must outlive the iterator and every segment. O(1) scratch,
    no heap allocation or byte copies. The original path is never mutated.
    """

    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = Self
    comptime Element = PathSegment[Self.origin]

    var _data: ImmSpan[UInt8, Self.origin]
    var _at: Int
    var _remaining: Int

    def __init__(out self, data: ImmSpan[UInt8, Self.origin]) raises URLError:
        """Check all pchars, slashes and escapes in O(n+1) before yielding.

        Require query and fragment delimiters to be escaped within paths.
        Report offsets relative to the original path including a leading slash.
        """
        var start = 1 if len(data) and data[0] == 47 else 0
        var count = 1 if len(data) > start else 0
        count = _scan_url[Self.width, False, 47](data, start, len(data), count)
        self._data = data
        self._at = start
        self._remaining = count

    def is_absolute(self) -> Bool:
        """Whether the original path starts with a literal slash, in O(1)."""
        return len(self._data) > 0 and self._data[0] == 47

    def __len__(self) -> Int:
        """Remaining segment count in O(1)."""
        return self._remaining

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Copy the current position in O(1) for independent iteration."""
        return self.copy()

    def __next__(mut self) raises StopIteration -> Self.Element:
        """Advance in O(segment bytes + 1), or raise at exhaustion.

        Earlier segments keep their original lifetime independently of this cursor.
        """
        if not self._remaining:
            raise StopIteration()
        var start = self._at
        var end = start
        while end < len(self._data) and self._data[end] != 47:
            end += 1
        self._at = end + 1 if end < len(self._data) else end
        self._remaining -= 1
        return Self.Element(self._data[start:end], start, end)
