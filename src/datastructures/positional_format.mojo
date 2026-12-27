"""Prepared positional patterns and writer-oriented field formatting."""
from std.collections import Span
from std.iter import Iterable, Iterator, StopIteration
from std.sys import bit_width_of, simd_width_of
from std.bit import pop_count
from std.memory import unsafe_memcpy
from ._lane_mask import _lane_mask
from .integer_text import format_integer


union FormatError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid byte offset, argument count, field policy or output size."""

    case invalid_pattern(Int)
    case index_overflow(Int)
    case argument_count(Int, Int)
    case invalid_base()
    case invalid_width()
    case too_large()
    case invalid_markers()
    case invalid_quote(Int)
    case invalid_escape(Int)


@fieldwise_init
struct _Piece(ImplicitlyCopyable):
    var begin: Int
    var end: Int
    var slot: Int


struct PositionalFormat(Copyable, Movable):
    """Prepare a reusable pattern with one-based %n% fields and %% escapes.

    The largest index sets the exact argument count, even for sparse
    references. Preparation owns the pattern and a linear list of pieces.
    """

    var _pattern: String
    var _pieces: List[_Piece]
    var _count: Int

    def __init__(out self, pattern: StringSpan) raises FormatError:
        """Parse all markers. Report malformed patterns by byte offset."""
        var data = pattern.as_bytes()
        var parts = List[_Piece]()
        var count = 0
        var begin = 0
        var i = 0
        while i < len(data):
            if data[i] != 37:
                i += 1
                continue
            var mark = i
            i += 1
            if i < len(data) and data[i] == 37:
                # The first percent is the last byte in a literal run.
                parts.append(_Piece(begin, i, -1))
                i += 1
                begin = i
                continue
            if i == len(data) or data[i] < 49 or data[i] > 57:
                raise FormatError.invalid_pattern(mark)
            var slot = 0
            while i < len(data) and 48 <= data[i] <= 57:
                var digit = Int(data[i]) - 48
                if slot > (Int.max - digit) // 10:
                    raise FormatError.index_overflow(i)
                slot = slot * 10 + digit
                i += 1
            if i == len(data) or data[i] != 37:
                raise FormatError.invalid_pattern(mark)
            parts.append(_Piece(begin, mark, slot - 1))
            count = max(count, slot)
            i += 1
            begin = i
        if begin < len(data):
            parts.append(_Piece(begin, len(data), -1))
        self._pattern = String(pattern)
        self._pieces = parts^
        self._count = count

    def argument_count(self) -> Int:
        """Required number of values. Zero for a literal pattern."""
        return self._count

    def _render[
        *Ts: Writable
    ](self, *args: *Ts) raises FormatError -> List[String]:
        if self._count != Ts.length:
            raise FormatError.argument_count(self._count, Ts.length)
        var values = List[String](capacity=Ts.length)
        comptime for j in range(Ts.length):
            values.append(String(args[j]))
        return values^

    def format_to[
        *Ts: Writable
    ](self, mut writer: Some[Writer], *args: *Ts) raises FormatError:
        """Check arity before output. Render each supplied value once.

        Work is linear in pieces, argument preparation and emitted bytes.
        Scratch holds one rendered string per supplied argument.
        """
        var values = self._render(*args)
        var raw = self._pattern.as_bytes()
        for part in self._pieces:
            if part.begin != part.end:
                # SAFETY: literal boundaries lie at pattern ends or ASCII %.
                writer.write(
                    StringSpan(unsafe_from_utf8=raw[part.begin : part.end])
                )
            if part.slot >= 0:
                writer.write(values[part.slot])

    def format[*Ts: Writable](self, *args: *Ts) raises FormatError -> String:
        """Expand the prepared pattern into an independent string."""
        var values = self._render(*args)
        var size = 0
        for part in self._pieces:
            var n = part.end - part.begin
            if n >= Int.max - size:
                raise FormatError.too_large()
            size += n
            if part.slot >= 0:
                var count = len(values[part.slot].as_bytes())
                if count >= Int.max - size:
                    raise FormatError.too_large()
                size += count
        # SAFETY: the previous pass checked the exact byte count.
        # Every literal is bounded by ASCII markers or pattern ends.
        # Each substitution is complete UTF-8. Both sources are disjoint
        # from this new buffer and each output byte is initialized once.
        var result = String(unsafe_uninit_length=size)
        var dst = result.unsafe_ptr_mut()
        var src = self._pattern.unsafe_ptr()
        var pos = 0
        for part in self._pieces:
            var n = part.end - part.begin
            if n:
                unsafe_memcpy(
                    dest=dst.unsafe_offset(pos),
                    src=src.unsafe_offset(part.begin),
                    count=n,
                )
                pos += n
            if part.slot >= 0:
                var piece = values[part.slot].as_bytes()
                if piece:
                    unsafe_memcpy(
                        dest=dst.unsafe_offset(pos),
                        src=piece.unsafe_ptr(),
                        count=len(piece),
                    )
                    pos += len(piece)
        return result^


def integer_field[
    d: DType, //
](
    value: Scalar[d],
    *,
    base: Int = 10,
    width: Int = 0,
    zero_pad: Bool = False,
    show_plus: Bool = False,
    upper: Bool = False,
    limit: Int = Int.max,
) raises FormatError -> String:
    """Format an 8- to 64-bit integer in base 2 through 36.

    Width is a minimum including sign. Put spaces before the sign
    or zeros after it. Reject excess length before allocating output.
    Time and output space are linear in the returned byte count.
    """
    comptime assert (
        d.is_integral() and 8 <= bit_width_of[d]() <= 64
    ), "integer field requires an 8 to 64 bit integer"
    if base < 2 or base > 36:
        raise FormatError.invalid_base()
    if width < 0:
        raise FormatError.invalid_width()
    var bytes = Array[UInt8, 65](fill=0)
    var size: Int
    try:
        if upper:
            size = format_integer[1, True](value, Span(bytes), base)
        else:
            size = format_integer(value, Span(bytes), base)
    except:
        # The checked base and 65 bytes cover even binary Int64.min.
        raise FormatError.invalid_base()
    var negative = bytes[0] == 45
    var needed = size + Int(show_plus and not negative)
    var n = max(needed, width)
    if n > limit or n == Int.max:
        raise FormatError.too_large()
    # SAFETY: padding, optional sign and digits fill exactly n bytes.
    # All bytes are ASCII and the output is unobserved until complete.
    var output = String(unsafe_uninit_length=n)
    var dst = output.as_bytes()
    var sign = Int(negative or show_plus)
    var pad = n - needed
    var offset = sign if zero_pad else 0
    var fill = UInt8(48) if zero_pad else UInt8(32)
    for i in range(pad):
        dst[offset + i] = fill
    if sign:
        dst[0 if zero_pad else pad] = 45 if negative else 43
    for i in range(size - Int(negative)):
        dst[pad + sign + i] = bytes[Int(negative) + i]
    return output^


def _markers(
    delimiter: StringSpan, escape: StringSpan
) raises FormatError -> Tuple[UInt8, UInt8]:
    var d = delimiter.as_bytes()
    var e = escape.as_bytes()
    if len(d) != 1 or len(e) != 1 or d[0] == e[0]:
        raise FormatError.invalid_markers()
    return d[0], e[0]


def quote_field[
    width: Int = min(64, simd_width_of[UInt8]())
](
    text: StringSpan, *, delimiter: StringSpan = '"', escape: StringSpan = "\\"
) raises FormatError -> String:
    """Enclose UTF-8 text, escaping each delimiter and escape byte.

    The two markers must be distinct ASCII characters. Work and
    output storage are linear in the text length plus one.
    """
    var d, e = _markers(delimiter, escape)
    var raw = text.as_bytes()
    comptime assert width in (1, 8, 16, 32, 64), "invalid quote scan width"
    var extra = 0
    var i = 0
    comptime if width > 1:
        while len(raw) - i >= width:
            # SAFETY: this whole group is inside the byte span.
            var group = raw.unsafe_ptr().unsafe_load[width=width](i)
            extra += Int(pop_count(_lane_mask(group.eq(d) | group.eq(e))))
            i += width
    while i < len(raw):
        extra += Int(raw[i] == d or raw[i] == e)
        i += 1
    if len(raw) > Int.max - 3 - extra:
        raise FormatError.too_large()
    # SAFETY: two delimiters enclose the unchanged UTF-8 bytes plus
    # one ASCII escape for each counted ASCII marker. No code point
    # can be split. Write every byte before returning the new string.
    var output = String(unsafe_uninit_length=len(raw) + extra + 2)
    var dst = output.as_bytes()
    dst[0] = d
    dst[len(dst) - 1] = d
    if not extra:
        if raw:
            # SAFETY: the two disjoint buffers have len(raw) inner bytes.
            unsafe_memcpy(
                dest=dst.unsafe_ptr().unsafe_offset(1),
                src=raw.unsafe_ptr(),
                count=len(raw),
            )
        return output^
    var pos = 1
    for c in raw:
        if c == d or c == e:
            dst[pos] = e
            pos += 1
        dst[pos] = c
        pos += 1
    return output^


def unquote_field(
    text: StringSpan, *, delimiter: StringSpan = '"', escape: StringSpan = "\\"
) raises FormatError -> String:
    """Decode one complete quoted field. Reject unknown escapes and suffixes.

    Work and result storage are linear in the field length plus one.
    """
    var d, e = _markers(delimiter, escape)
    var raw = text.as_bytes()
    if not raw or raw[0] != d:
        raise FormatError.invalid_quote(0)
    var output = String(capacity_bytes=len(raw) - 1)
    var begin = 1
    var i = 1
    while i < len(raw):
        if raw[i] == d:
            if i != len(raw) - 1:
                raise FormatError.invalid_quote(i + 1)
            # SAFETY: ASCII markers bound every complete UTF-8 run.
            output.write(StringSpan(unsafe_from_utf8=raw[begin:i]))
            return output^
        if raw[i] == e:
            if i + 1 == len(raw) or (raw[i + 1] != d and raw[i + 1] != e):
                raise FormatError.invalid_escape(i)
            # SAFETY: both boundaries lie on ASCII marker bytes.
            output.write(StringSpan(unsafe_from_utf8=raw[begin:i]))
            i += 1
            begin = i
        i += 1
    raise FormatError.invalid_quote(len(raw))


def write_join[
    origin: ImmOrigin, U: Iterable
](
    mut writer: Some[Writer], ref[origin] values: U, delimiter: StringSpan
) where conforms_to(U.IteratorType[origin].Element, Writable) and conforms_to(
    U.IteratorType[origin].Element, Deinitable
):
    """Write values in iteration order with a separator between neighbors.

    Retain no references and buffer no values. One traversal with
    constant extra state beyond iterator, formatting and writer costs.
    """
    var items: U.IteratorType[origin] = iter(values)
    write_join_iter(writer, items, delimiter)


def write_join_iter[
    I: Iterator
](
    mut writer: Some[Writer], mut items: I, delimiter: StringSpan
) where conforms_to(I.Element, Writable) and conforms_to(I.Element, Deinitable):
    """Write all remaining iterator items, leaving it exhausted."""
    var first = True
    try:
        while True:
            var item = next(items)
            if not first:
                writer.write(delimiter)
            item.write_to(writer)
            first = False
    except StopIteration:
        pass
