"""Borrow XML token boundaries without building a tree."""

from std.collections import ImmSpan
from ._lane_search import _Equals, _find_lane
from .property_xml import XMLError, _append_xml


enum XMLTokenKind(Equatable, ImplicitlyCopyable, Writable):
    """Opening tags end in either end_open or empty_end after any attributes."""

    case declaration
    case opening
    case attribute
    case end_open
    case empty_end
    case closing
    case text
    case cdata
    case comment


@fieldwise_init
struct XMLToken[o: ImmOrigin](ImplicitlyCopyable):
    """A borrowed token with half-open byte bounds. See docs/property-xml.md.

    Copies borrow the same storage. Keep the source stationary even
    after the cursor dies. Name and raw value omit enclosing delimiters
    except that the declaration's raw value includes both delimiters.
    """

    var kind: XMLTokenKind
    var name: StringSpan[Self.o]
    var raw: StringSpan[Self.o]
    var start: Int
    var end: Int
    var raw_start: Int

    def _append[width: Int](self, mut out: String) raises XMLError:
        if self.kind == XMLTokenKind.text:
            _append_xml[width, False, False](out, self.raw, self.raw_start)
        elif self.kind == XMLTokenKind.attribute:
            _append_xml[width, True, False](out, self.raw, self.raw_start)
        elif self.kind == XMLTokenKind.declaration:
            out.write(self.raw)
        else:
            _append_xml[width, False, True](out, self.raw, self.raw_start)

    def decoded[width: Int = 1](self) raises XMLError -> String:
        """Return owned raw content after XML normalization and validation.

        Use only tokens as emitted. Report source byte offsets. Absent
        content gives empty text. O(1+raw bytes) time and storage.
        """
        var out = String()
        self._append[width](out)
        return out^


def _space(c: UInt8) -> Bool:
    return c == 32 or c == 9 or c == 10 or c == 13


def _skip(raw: ImmSpan[UInt8, _], var i: Int) -> Int:
    while i < len(raw) and _space(raw[i]):
        i += 1
    return i


def _name_char(c: Int, first: Bool) -> Bool:
    # XML 1.0 fifth edition, productions 4 and 4a.
    if c < 128:
        return (
            65 <= c <= 90
            or 97 <= c <= 122
            or c == 58
            or c == 95
            or (not first and (48 <= c <= 57 or c == 45 or c == 46))
        )
    return (
        0xC0 <= c <= 0xD6
        or 0xD8 <= c <= 0xF6
        or 0xF8 <= c <= 0x2FF
        or 0x370 <= c <= 0x37D
        or 0x37F <= c <= 0x1FFF
        or 0x200C <= c <= 0x200D
        or 0x2070 <= c <= 0x218F
        or 0x2C00 <= c <= 0x2FEF
        or 0x3001 <= c <= 0xD7FF
        or 0xF900 <= c <= 0xFDCF
        or 0xFDF0 <= c <= 0xFFFD
        or 0x10000 <= c <= 0xEFFFF
        or (
            not first
            and (c == 0xB7 or 0x300 <= c <= 0x36F or 0x203F <= c <= 0x2040)
        )
    )


def _name_end(s: StringSpan, start: Int) -> Int:
    var i = start
    for cp in s[byte=start:].codepoints():
        if not _name_char(Int(cp), i == start):
            break
        i += cp.utf8_byte_length()
    return i


def _quoted[
    width: Int
](raw: ImmSpan[UInt8, _], after: Int) raises XMLError -> Tuple[Int, Int]:
    var i = _skip(raw, after)
    if i == len(raw) or raw[i] != 61:
        raise XMLError.syntax(i)
    i = _skip(raw, i + 1)
    if i == len(raw) or (raw[i] != 34 and raw[i] != 39):
        raise XMLError.syntax(i)
    var start = i + 1
    var end = start + _find_lane[width, True](
        raw[start:], _Equals[DType.uint8](raw[i])
    )
    if end == len(raw):
        raise XMLError.unterminated(end)
    return start, end


def _utf8_encoding(s: StringSpan) -> Bool:
    var b = s.as_bytes()
    return (
        len(b) == 5
        and (b[0] | 32) == 117
        and (b[1] | 32) == 116
        and (b[2] | 32) == 102
        and b[3] == 45
        and b[4] == 56
    )


def _declaration_end(s: StringSpan, start: Int) raises XMLError -> Int:
    var raw = s.as_bytes()
    var i = start + 5
    var phase = 0
    while True:
        var name = _skip(raw, i)
        if phase and s[byte=name:].startswith("?>"):
            return name + 2
        if name == i:
            raise XMLError.declaration(start)
        var end = _name_end(s, name)
        var field = s[byte=name:end]
        var a: Int
        var b: Int
        try:
            a, b = _quoted[1](raw, end)
        except:
            raise XMLError.declaration(start)
        var value = s[byte=a:b]
        if phase == 0 and field == "version" and value == "1.0":
            phase = 1
        elif phase == 1 and field == "encoding" and _utf8_encoding(value):
            phase = 2
        elif (
            (phase == 1 or phase == 2)
            and field == "standalone"
            and (value == "yes" or value == "no")
        ):
            phase = 3
        else:
            raise XMLError.declaration(start)
        i = b + 1


struct XMLLexer[o: ImmOrigin](Copyable, Movable):
    """A borrowing lexer. Copies independently resume from the same boundary."""

    var _source: StringSpan[Self.o]
    var _pos: Int
    var _in_tag: Bool

    def __init__(out self, source: StringSpan[Self.o]):
        """Borrow for O(1) time and space. Skip one initial UTF-8 BOM."""
        self._source = source
        self._pos = 3 if source.startswith("\ufeff") else 0
        self._in_tag = False

    def _pull[width: Int](self) raises XMLError -> XMLToken[Self.o]:
        var s = self._source
        var raw = s.as_bytes()
        var n = len(raw)
        var start = self._pos
        var empty = s[byte=start:start]
        comptime K = XMLTokenKind
        if self._in_tag:
            var i = _skip(raw, start)
            if i == n:
                raise XMLError.unterminated(n)
            if raw[i] == 62:
                return {K.end_open, empty, empty, i, i + 1, i}
            if raw[i] == 47:
                if i + 1 == n or raw[i + 1] != 62:
                    raise XMLError.syntax(i + 1)
                return {K.empty_end, empty, empty, i, i + 2, i}
            if start == i:
                raise XMLError.syntax(i)
            var end = _name_end(s, i)
            if end == i:
                raise XMLError.syntax(i)
            var (a, b) = _quoted[width](raw, end)
            return {K.attribute, s[byte=i:end], s[byte=a:b], i, b + 1, a}
        if raw[start] != 60:
            var end = start + _find_lane[width, True](
                raw[start:], _Equals[DType.uint8](60)
            )
            return {K.text, empty, s[byte=start:end], start, end, start}
        var rest = s[byte=start:]
        if rest.startswith("<!--"):
            var at = s.find("--", start + 4)
            if not at:
                raise XMLError.unterminated(n)
            var i = at.value()
            if i + 2 == n or raw[i + 2] != 62:
                raise XMLError.syntax(i)
            return {
                K.comment,
                empty,
                s[byte = start + 4 : i],
                start,
                i + 3,
                start + 4,
            }
        if rest.startswith("<![CDATA["):
            var at = s.find("]]>", start + 9)
            if not at:
                raise XMLError.unterminated(n)
            var i = at.value()
            return {
                K.cdata,
                empty,
                s[byte = start + 9 : i],
                start,
                i + 3,
                start + 9,
            }
        if (
            (start == 0 or (start == 3 and s.startswith("\ufeff")))
            and rest.startswith("<?xml")
            and (n == start + 5 or _space(raw[start + 5]))
        ):
            var end = _declaration_end(s, start)
            return {K.declaration, empty, s[byte=start:end], start, end, start}
        if rest.startswith("<!") or rest.startswith("<?"):
            raise XMLError.unsupported(start)
        var closing = rest.startswith("</")
        var begin = start + 1 + Int(closing)
        var stop = _name_end(s, begin)
        if stop == begin:
            raise XMLError.syntax(begin)
        var name = s[byte=begin:stop]
        if closing:
            var end = _skip(raw, stop)
            if end == n or raw[end] != 62:
                raise XMLError.syntax(end)
            return {K.closing, name, empty, start, end + 1, start}
        return {K.opening, name, empty, start, stop, start}

    def next[
        width: Int = 1
    ](mut self) raises XMLError -> Optional[XMLToken[Self.o]]:
        """Lend the next token, or None after exhaustion or on empty input.

        Keep position on lexical errors. Decode raw values separately.
        O(1+bytes inspected) time and O(1) space at fixed width.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid XML width"
        if self._pos == self._source.byte_length() and not self._in_tag:
            return None
        var token = self._pull[width]()
        self._pos = token.end
        self._in_tag = (
            token.kind == XMLTokenKind.opening
            or token.kind == XMLTokenKind.attribute
        )
        return token
