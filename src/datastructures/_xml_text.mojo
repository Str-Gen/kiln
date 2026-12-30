"""Common XML 1.0 character checks and escaping for documents and GraphML."""

from std.bit import count_trailing_zeros
from ._lane_mask import _lane_mask
from ._lane_search import _find_lane
from .stable_partition import LanePredicate


def _xml_character(c: Int) -> Bool:
    return (
        c == 9
        or c == 10
        or c == 13
        or 32 <= c <= 0xD7FF
        or 0xE000 <= c <= 0xFFFD
        or 0x10000 <= c <= 0x10FFFF
    )


@fieldwise_init
struct _PossibleControl(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        # In a valid UTF-8 span both excluded non-ASCII scalars start
        # with EF. Scalar validation distinguishes them from legal text.
        return (x.lt(32) & x.ne(9) & x.ne(10) & x.ne(13)) | x.eq(0xEF)


def _valid_xml[width: Int](text: StringSpan) -> Bool:
    comptime if width > 1:
        var raw = text.as_bytes()
        if _find_lane[width, True, False, False](
            raw, _PossibleControl()
        ) == len(raw):
            return True
    for cp in text.codepoints():
        if not _xml_character(Int(cp)):
            return False
    return True


@inline(.always)
def _entity[
    attribute: Bool
](
    mut writer: Some[Writer], text: StringSpan, start: Int, i: Int, c: UInt8
) -> Int:
    if c == 38:
        writer.write(text[byte=start:i], "&amp;")
    elif c == 60:
        writer.write(text[byte=start:i], "&lt;")
    elif c == 62:
        writer.write(text[byte=start:i], "&gt;")
    elif c == 34:
        writer.write(text[byte=start:i], "&quot;")
    elif c == 39:
        writer.write(text[byte=start:i], "&apos;")
    elif c == 13:
        writer.write(text[byte=start:i], "&#13;")
    elif attribute and c == 9:
        writer.write(text[byte=start:i], "&#9;")
    elif attribute and c == 10:
        writer.write(text[byte=start:i], "&#10;")
    else:
        return start
    return i + 1


def _xml[
    attribute: Bool, width: Int = 1
](mut writer: Some[Writer], text: StringSpan):
    # Prevalidated UTF-8. Only cut next to single-byte ASCII characters.
    var raw = text.as_bytes()
    var start = 0
    var i = 0
    comptime if width > 1:
        var src = raw.unsafe_ptr()
        while i <= len(raw) - width:
            # SAFETY: the entire group fits. UInt8 needs only byte alignment.
            var x = src.unsafe_load[width=width](i)
            var hit = (
                x.eq(38) | x.eq(60) | x.eq(62) | x.eq(34) | x.eq(39) | x.eq(13)
            )
            comptime if attribute:
                hit |= x.eq(9) | x.eq(10)
            var bits = _lane_mask(hit)
            while bits:
                var pos = i + Int(count_trailing_zeros(bits))
                start = _entity[attribute](writer, text, start, pos, raw[pos])
                bits &= bits - 1
            i += width
    while i < len(raw):
        start = _entity[attribute](writer, text, start, i, raw[i])
        i += 1
    writer.write(text[byte=start:])
