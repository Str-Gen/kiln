"""Checked byte replacement templates. Literal parts borrow by offset only."""
from std.collections import ImmSpan
from ._regex_capture import RegexMatch
from ._regex_compile import RegexError
from .byte_split import ByteRange


@fieldwise_init
struct _Part(ImplicitlyCopyable):
    var literal: ByteRange
    var number: Int

    def span(self, hit: RegexMatch) raises RegexError -> ByteRange:
        if self.number < 0:
            return self.literal
        if case .some(s) = hit.group(self.number):
            return s
        return ByteRange(0, 0)


def _template(
    fmt: ImmSpan[UInt8, _], groups: Int
) raises RegexError -> List[_Part]:
    var parts = List[_Part]()
    var start = 0
    var i = 0
    while i < len(fmt):
        if fmt[i] != 36:
            i += 1
            continue
        if i > start:
            parts.append(_Part(ByteRange(start, i), -1))
        var dollar = i
        i += 1
        if i == len(fmt):
            raise RegexError.invalid_reference(dollar)
        if fmt[i] == 36:
            # Include the second dollar in the next literal run.
            start = i
            i += 1
            continue
        var number = 0
        if fmt[i] == 38:
            i += 1
        else:
            var braced = fmt[i] == 123
            if braced:
                i += 1
            var first = i
            while i < len(fmt) and 48 <= fmt[i] <= 57:
                var digit = Int(fmt[i]) - 48
                if digit > groups or number > (groups - digit) // 10:
                    raise RegexError.invalid_reference(dollar)
                number = number * 10 + digit
                i += 1
            if i == first:
                raise RegexError.invalid_reference(dollar)
            if braced:
                if i == len(fmt) or fmt[i] != 125:
                    raise RegexError.invalid_reference(dollar)
                i += 1
        parts.append(_Part(ByteRange(0, 0), number))
        start = i
    if start < len(fmt):
        parts.append(_Part(ByteRange(start, len(fmt)), -1))
    return parts^


def _expand(
    data: ImmSpan[UInt8, _],
    fmt: ImmSpan[UInt8, _],
    parts: List[_Part],
    hits: List[RegexMatch],
    limit: Int,
) raises RegexError -> List[UInt8]:
    var size = len(data)
    for hit in hits:
        size -= len(hit.whole())
    if size > limit:
        raise RegexError.too_large()
    for hit in hits:
        for part in parts:
            var n = len(part.span(hit))
            if n > limit - size:
                raise RegexError.too_large()
            size += n
    var result = List[UInt8](capacity=size)
    var cursor = 0
    for hit in hits:
        result.extend(data[cursor : hit.whole().start])
        for part in parts:
            var span = part.span(hit)
            if part.number < 0:
                result.extend(fmt[span.start : span.stop])
            else:
                result.extend(data[span.start : span.stop])
        cursor = hit.whole().stop
    result.extend(data[cursor:])
    return result^
