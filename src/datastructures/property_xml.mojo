"""Bounded XML processing without external resolution. See docs/property-xml.md."""
from ._ascii_digits import _digits
from ._lane_search import _Hits
from .stable_partition import LanePredicate


union XMLError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed XML or an exceeded limit. Byte offsets start at zero."""

    case reference(Int)
    case character(Int)
    case markup(Int)
    case syntax(Int)
    case unterminated(Int)
    case unsupported(Int)
    case declaration(Int)
    case invalid_limit()
    case byte_limit(Int)
    case depth_limit(Int)
    case node_limit(Int)
    case duplicate_attribute(Int)
    case outside(Int)
    case no_root(Int)
    case multiple_roots(Int)
    case mismatched_close(Int)
    case missing_close(Int)


def _xml_character(c: Int) -> Bool:
    return (
        c == 9
        or c == 10
        or c == 13
        or 32 <= c <= 0xD7FF
        or 0xE000 <= c <= 0xFFFD
        or 0x10000 <= c <= 0x10FFFF
    )


def _reference(
    mut out: String, text: StringSpan, offset: Int
) raises XMLError -> Int:
    # Called on a suffix starting with '&'. Return the consumed byte count.
    var raw = text.as_bytes()
    if len(raw) >= 2 and raw[1] == 35:
        var base = 10
        var start = 2
        if len(raw) >= 3 and raw[2] == 120:
            base = 16
            start = 3
        var i = start
        var cp = 0
        while i < len(raw) and raw[i] != 59:
            var v = Int(_digits[1](raw[i]))
            if v >= base:
                raise XMLError.reference(offset)
            # Previous cp <= 0x10FFFF, so even the rejecting step fits.
            cp = cp * base + v
            if cp > 0x10FFFF:
                raise XMLError.reference(offset)
            i += 1
        if i == len(raw) or i == start or not _xml_character(cp):
            raise XMLError.reference(offset)
        out.write(chr(cp))
        return i + 1
    if text.startswith("&amp;"):
        out.write("&")
        return 5
    if text.startswith("&lt;"):
        out.write("<")
        return 4
    if text.startswith("&gt;"):
        out.write(">")
        return 4
    if text.startswith("&quot;"):
        out.write('"')
        return 6
    if text.startswith("&apos;"):
        out.write("'")
        return 6
    raise XMLError.reference(offset)


@fieldwise_init
struct _XMLHit[attribute: Bool, literal: Bool](LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        # In UTF-8 both forbidden non-ASCII scalars start with EF.
        var hit = c.lt(32) | c.eq(0xEF)
        comptime if not Self.attribute:
            hit &= c.ne(9) & c.ne(10)
        comptime if not Self.literal:
            hit |= c.eq(38) | c.eq(60)
            comptime if not Self.attribute:
                hit |= c.eq(93)
        return hit


def _append_xml[
    width: Int, attribute: Bool, literal: Bool
](mut out: String, text: StringSpan, base: Int) raises XMLError:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid XML width"
    var raw = text.as_bytes()
    var start = 0
    var i = 0
    var hits = _Hits[width]()
    while i < len(raw):
        var pos = hits.next(raw, i, _XMLHit[attribute, literal]())
        if pos == len(raw):
            break
        var c = raw[pos]
        i = pos + 1
        if c == 0xEF:
            # Valid UTF-8 guarantees two continuation bytes here.
            if raw[pos + 1] == 0xBF and raw[pos + 2] >= 0xBE:
                raise XMLError.character(base + pos)
            i += 2
            continue
        if c == 93:
            if i < len(raw) - 1 and raw[i] == 93 and raw[i + 1] == 62:
                raise XMLError.markup(base + pos)
            continue
        if c == 60:
            raise XMLError.markup(base + pos)
        out.write(text[byte=start:pos])
        if c == 38:
            i = pos + _reference(out, text[byte=pos:], base + pos)
        elif c == 13 or (attribute and (c == 9 or c == 10)):
            if c == 13 and i < len(raw) and raw[i] == 10:
                i += 1
            out.write(" " if attribute else "\n")
        else:
            raise XMLError.character(base + pos)
        start = i
    out.write(text[byte=start:])


def unescape_xml[
    width: Int = 1, attribute: Bool = False
](text: StringSpan) raises XMLError -> String:
    """Decode a borrowed XML fragment once. Return owned text, even if empty.

    Accept only the five predefined names and legal XML character
    references. Normalize literal whitespace according to context.
    See docs/property-xml.md for delimiters, errors and permitted widths.
    O(1+b) time and storage for b UTF-8 bytes.
    """
    var out = String()
    _append_xml[width, attribute, False](out, text, 0)
    return out^
