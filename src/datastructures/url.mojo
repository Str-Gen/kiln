"""URI byte components. See docs/url.md."""

from std.collections import Array, ImmSpan


union URLError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte offsets relative to the original input or alphabet."""

    case invalid_alphabet(Int)
    case invalid_character(Int)
    case invalid_scheme(Int)
    case invalid_literal(Int)
    case invalid_port(Int)
    case invalid_escape(Int)
    case incomplete_escape(Int)
    case length_overflow()


def _hex_digit(c: UInt8, at: Int) raises URLError -> UInt8:
    if c >= 48 and c <= 57:
        return c - 48
    var letter = c | 32
    if letter >= 97 and letter <= 102:
        return letter - 87
    raise URLError.invalid_escape(at)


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


struct QueryPairs[origin: ImmOrigin](
    ImplicitlyCopyable, Iterable, Iterator, Sized
):
    """Validate and iterate over a borrowed URI query in original order.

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
        var i = 0
        while i < len(data):
            var c = data[i]
            if c == 37:
                _ = _escape(data, i)
                i += 3
                continue
            if c == 38:
                if count == Int.max:
                    raise URLError.length_overflow()
                count += 1
            elif not (_pchar(c) or c == 47 or c == 63):
                raise URLError.invalid_character(i)
            i += 1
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


struct PathSegments[origin: ImmOrigin](
    ImplicitlyCopyable, Iterable, Iterator, Sized
):
    """Validate a URI path and borrow its segments without decoding.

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
        var i = start
        while i < len(data):
            var c = data[i]
            if c == 37:
                _ = _escape(data, i)
                i += 3
                continue
            if c == 47:
                count += 1
            elif not _pchar(c):
                raise URLError.invalid_character(i)
            i += 1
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
