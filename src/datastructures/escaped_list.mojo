"""Parse a backslash-style escaped list with configurable marker bytes."""
from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from ._byte_mask import _byte_mask


union EscapedListError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid markers or the zero-based byte index of the introducing marker.
    """

    case invalid_dialect()
    case dangling_escape(Int)
    case unknown_escape(Int)
    case unclosed_quote(Int)
    case out_of_bounds(Int)


trait _FieldSink:
    """Append decoded bytes and close fields without exposing partial output."""

    def _literal(mut self, data: ImmSpan[UInt8, _]):
        ...

    def _escaped(mut self, x: UInt8):
        ...

    def _end(mut self):
        ...


@inline(.always)
def _append_literal(mut target: List[UInt8], data: ImmSpan[UInt8, _]):
    # A single character between adjacent markers is common.
    if len(data) == 1:
        target.append(data[0])
    elif len(data):
        target.extend(data)


@fieldwise_init
struct _Separate(_FieldSink):
    var field: List[UInt8]
    var items: List[List[UInt8]]

    def _literal(mut self, data: ImmSpan[UInt8, _]):
        _append_literal(self.field, data)

    def _escaped(mut self, x: UInt8):
        self.field.append(x)

    def _end(mut self):
        self.items.append(self.field^)
        self.field = List[UInt8]()

    def take(deinit self) -> List[List[UInt8]]:
        return self.items^


struct EscapedFields(Copyable, Movable, Sized, _FieldSink):
    """Owned decoded bytes and one end offset per field.

    Indexing borrows immutable bytes until the owner moves or dies.
    Deep copies cost O(bytes + fields + 1), moves O(1).
    """

    var _data: List[UInt8]
    var _ends: List[Int]

    def __init__(out self):
        """Create an empty collection in O(1)."""
        self._data = List[UInt8]()
        self._ends = List[Int]()

    def __len__(self) -> Int:
        """Return the number of fields, including empty ones, in O(1)."""
        return len(self._ends)

    @inline(.always)
    def __getitem__(
        self, i: Int
    ) raises EscapedListError -> ImmSpan[UInt8, origin_of(self._data[0])]:
        """Borrow field i in O(1). Reject indices outside [0,len(self))."""
        if i < 0 or i >= len(self):
            raise EscapedListError.out_of_bounds(i)
        var start = self._ends[i - 1] if i else 0
        return self._data[start : self._ends[i]]

    def _literal(mut self, data: ImmSpan[UInt8, _]):
        _append_literal(self._data, data)

    def _escaped(mut self, x: UInt8):
        self._data.append(x)

    def _end(mut self):
        self._ends.append(len(self._data))


@fieldwise_init
struct _Decoder:
    var delimiter: UInt8
    var quote: UInt8
    var escape: UInt8
    var start: Int
    var opening: Int

    @inline(.always)
    def markers[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.eq(self.delimiter) | x.eq(self.quote) | x.eq(self.escape)

    @inline(.always)
    def visit(
        mut self,
        data: ImmSpan[UInt8, _],
        pos: Int,
        mut output: Some[_FieldSink],
    ) raises EscapedListError:
        # A previous escape may already have consumed this marker.
        if pos < self.start:
            return
        var c = data[pos]
        if c == self.delimiter and self.opening >= 0:
            return
        if pos > self.start:
            output._literal(data[self.start : pos])
        self.start = pos + 1
        if c == self.escape:
            if self.start == len(data):
                raise EscapedListError.dangling_escape(pos)
            var escaped = data[self.start]
            if escaped == 110:
                output._escaped(10)
            elif self.markers[1](escaped):
                output._escaped(escaped)
            else:
                raise EscapedListError.unknown_escape(pos)
            self.start += 1
        elif c == self.quote:
            self.opening = pos if self.opening < 0 else -1
        else:
            output._end()


def _decode[
    width: Int, strict_quotes: Bool
](
    data: ImmSpan[UInt8, _],
    delimiter: UInt8,
    quote: UInt8,
    escape: UInt8,
    mut output: Some[_FieldSink],
) raises EscapedListError:
    comptime assert width in (
        1,
        8,
        16,
        32,
        64,
    ), "escaped list width must be 1, 8, 16, 32 or 64"
    if delimiter == quote or delimiter == escape or quote == escape:
        raise EscapedListError.invalid_dialect()
    if not len(data):
        return
    var state = _Decoder(delimiter, quote, escape, 0, -1)
    var i = 0
    comptime if width > 1:
        var src = data.unsafe_ptr()
        while i <= len(data) - width:
            # SAFETY: all width bytes are inside the input span.
            var group = src.unsafe_load[width=width](i)
            var bits = _byte_mask(state.markers[width](group))
            while bits:
                state.visit(data, i + Int(count_trailing_zeros(bits)), output)
                bits &= bits - 1
            i += width
    # Fold unmarked bytes into one literal run. A consumed escape
    # advances start by two. Quoted delimiters leave it unchanged.
    while i < len(data):
        while i < len(data) and not state.markers[1](data[i]):
            i += 1
        if i < len(data):
            state.visit(data, i, output)
            i = max(i + 1, state.start)
    comptime if strict_quotes:
        if state.opening >= 0:
            raise EscapedListError.unclosed_quote(state.opening)
    output._literal(data[state.start :])
    output._end()


def decode_escaped_list[
    width: Int = 1, strict_quotes: Bool = False
](
    data: ImmSpan[UInt8, _],
    delimiter: UInt8 = 44,
    quote: UInt8 = 34,
    escape: UInt8 = 92,
) raises EscapedListError -> List[List[UInt8]]:
    """Return decoded, independently owned fields without modifying input.

    Require distinct marker bytes. Quote toggles literal delimiters.
    Escaped lowercase n always means newline. Other escaped markers
    keep their value. A trailing
    escape or an unknown escape raises at its introducer. By default an
    unmatched quote covers the rest. strict_quotes rejects it at its
    opening byte. Empty input gives zero fields. Keep empty fields at
    separators, including the last. O(n+1) work and O(n+1) stored bytes
    and field metadata. Use width 1, 8, 16, 32 or 64.
    """
    var target = _Separate(List[UInt8](), List[List[UInt8]]())
    _decode[width, strict_quotes](data, delimiter, quote, escape, target)
    return target^.take()


def decode_escaped_fields[
    width: Int = 1, strict_quotes: Bool = False
](
    data: ImmSpan[UInt8, _],
    delimiter: UInt8 = 44,
    quote: UInt8 = 34,
    escape: UInt8 = 92,
) raises EscapedListError -> EscapedFields:
    """Decode with the same grammar and errors into contiguous storage.

    Empty input gives no fields. Preserve empty fields around separators.
    Require distinct marker bytes and width 1, 8, 16, 32 or 64. Borrow
    without mutation. Return independent storage for the input's decoded
    bytes and field boundaries. O(n+1) time and space. Field views borrow
    this result, never the input.
    """
    var target = EscapedFields()
    target._data.reserve(len(data))
    _decode[width, strict_quotes](data, delimiter, quote, escape, target)
    return target^
