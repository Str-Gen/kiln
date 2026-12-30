"""Stream quoted paths, erase disjoint matches and join selected byte fields."""
from std.collections import ImmSpan
from ._lane_search import _find_lane, _group_search
from .stable_partition import LanePredicate
from .text_operations import TextError, _case_byte, _case_block, _join_length
from .kmp import KMPPattern
from .byte_replace import _copy_input


union QuotedPathError(Equatable, ImplicitlyCopyable, Writable):
    """Absolute UTF-8 byte positions for one failed extraction."""

    case invalid_start(Int)
    case missing_field(Int)
    case invalid_escape(Int)
    case missing_quote(Int)


@fieldwise_init
struct QuotedPath(Copyable, Movable):
    """An owned field spelling and the first unconsumed source byte."""

    var text: String
    var next: Int


@fieldwise_init
struct _Marker[lines: Bool](LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        comptime if Self.lines:
            return x.eq(34) | x.eq(92) | x.eq(10)
        else:
            return x.eq(34) | x.eq(92)


def write_quoted_path[
    width: Int = 1
](mut writer: Some[Writer], text: StringSpan):
    """Write a double-quoted spelling to a writer, preserving embedded NUL.

    Escape double quotes and backslashes. Borrow text only for this call.
    O(1+bytes) work, O(width) scratch excluding the writer. Use widths
    1, 8, 16, 32 or 64. No filesystem operations.
    """
    comptime assert width in (1, 8, 16, 32, 64), "invalid path scan width"
    _write_quoted[width, False](writer, text)


def _write_quoted[
    width: Int, lines: Bool
](mut writer: Some[Writer], text: StringSpan):
    writer.write('"')
    var raw = text.as_bytes()
    var begin = 0
    var i = 0
    while i < len(raw):
        i += _find_lane[width, True](raw[i:], _Marker[lines]())
        if i == len(raw):
            break
        # Both endpoints are at ASCII markers or at the start of text.
        writer.write(text[byte=begin:i], "\\")
        begin = i
        comptime if lines:
            if raw[i] == 10:
                writer.write("n")
                begin += 1
        i += 1
    writer.write(text[byte=begin:], '"')


def _space(c: UInt8) -> Bool:
    return c == 32 or 9 <= c <= 13


def read_quoted_path(
    text: StringSpan, start: Int = 0
) raises QuotedPathError -> QuotedPath:
    """Extract one field from a character boundary after ASCII whitespace.

    Backslash escapes the next character only in a quoted field. A bare
    field ends before whitespace. Return an independent string and the
    first unused byte. Report invalid start, empty input after skipping,
    dangling backslash or missing closing quote. O(1+consumed bytes)
    work and owned output, O(1) scratch. No filesystem operations.
    """
    var raw = text.as_bytes()
    if (
        start < 0
        or start > len(raw)
        or (start < len(raw) and (raw[start] & 192) == 128)
    ):
        raise QuotedPathError.invalid_start(start)
    var i = start
    while i < len(raw) and _space(raw[i]):
        i += 1
    if i == len(raw):
        raise QuotedPathError.missing_field(i)
    if raw[i] != 34:
        var first = i
        while i < len(raw) and not _space(raw[i]):
            i += 1
        return QuotedPath(String(text[byte=first:i]), i)
    i += 1
    var begin = i
    var value = String()
    while i < len(raw):
        if raw[i] == 34:
            value.write(text[byte=begin:i])
            return QuotedPath(value^, i + 1)
        if raw[i] == 92:
            if len(raw) - i == 1:
                raise QuotedPathError.invalid_escape(i)
            value.write(text[byte=begin:i])
            i += 1
            begin = i
        i += 1
    raise QuotedPathError.missing_quote(i)


@fieldwise_init
struct _Candidate[fold: Bool](LanePredicate):
    comptime dtype = DType.uint8
    var target: UInt8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        comptime if Self.fold:
            return _case_block[False, width](x).eq(self.target)
        else:
            return x.eq(self.target)


def _short_occurrence[
    w: Int, fold: Bool, back: Bool
](data: ImmSpan[UInt8, _], pat: ImmSpan[UInt8, _], var skip: Int) -> Int:
    # Each lane represents a complete candidate start, even in reverse.
    var lo = 0
    var hi = len(data)
    var m = len(pat)
    var src = data.unsafe_ptr()
    while hi - lo >= m:
        var n = hi - lo - m + 1
        var hit = n
        if n >= w:

            def matches(i: Int) {lo, src, pat, m} -> SIMD[.bool, w]:
                # SAFETY: all w starts from lo+i are at most hi-m,
                # so the last shifted load ends before hi.
                var mask = SIMD[.bool, w](fill=True)
                for j in range(m):
                    var x = src.unsafe_load[width=w](lo + i + j)
                    comptime if fold:
                        mask &= _case_block[False, w](x).eq(
                            _case_byte[False](pat[j])
                        )
                    else:
                        mask &= x.eq(pat[j])
                    if not mask.reduce_or():
                        break
                return mask

            hit = _group_search[w, back](n, matches)
        else:
            for k in range(n):
                var i = n - 1 - k if back else k
                var j = 0
                while j < m:
                    var x = data[lo + i + j]
                    var y = pat[j]
                    comptime if fold:
                        x = _case_byte[False](x)
                        y = _case_byte[False](y)
                    if x != y:
                        break
                    j += 1
                if j == m:
                    hit = i
                    break
        if hit == n:
            break
        if skip == 0:
            return lo + hit
        skip -= 1
        comptime if back:
            hi = lo + hit
        else:
            lo += hit + m
    return -1


def _occurrence[
    w: Int, fold: Bool, back: Bool
](data: ImmSpan[UInt8, _], pat: ImmSpan[UInt8, _], var skip: Int) -> Int:
    var m = len(pat)
    if m == 0 or skip >= len(data) // m:
        return -1
    comptime if w > 1:
        if m <= 8:
            return _short_occurrence[w, fold, back](data, pat, skip)
    var needle = List[UInt8](capacity=m)
    for i in range(m):
        var c = pat[m - 1 - i if back else i]
        needle.append(_case_byte[False](c) if fold else c)
    var plan = KMPPattern[UInt8](needle)
    var first = _Candidate[fold](needle[0])
    var seen = 0
    var matched = 0
    while seen < len(data):
        if matched == 0:
            comptime if back:
                var at = _find_lane[w, True, True](
                    data[: len(data) - seen], first
                )
                if at == len(data) - seen:
                    break
                seen = len(data) - 1 - at
            else:
                seen += _find_lane[w, True](data[seen:], first)
            if seen == len(data):
                break
        var c = data[len(data) - seen - 1 if back else seen]
        matched = plan._advance(matched, _case_byte[False](c) if fold else c)
        seen += 1
        if matched == m:
            if skip == 0:
                return len(data) - seen if back else seen - m
            # A complete hit consumes the whole pattern in scan order.
            matched = 0
            skip -= 1
    return -1


def erase_nth[
    width: Int = 1, fold_ascii: Bool = False
](data: ImmSpan[UInt8, _], pattern: ImmSpan[UInt8, _], index: Int) -> List[
    UInt8
]:
    """Own a byte copy with the selected disjoint occurrence removed.

    Zero counts from the left. Minus one counts from the right, with
    matching also proceeding from that end. Fold only ASCII letters
    when requested. An empty or missing pattern removes nothing. Read
    overlapping spans without mutation. O(1+n+m) work and O(m+width)
    scratch for n bytes, m pattern bytes. Use width 1, 8, 16, 32 or 64.
    """
    comptime assert width in (1, 8, 16, 32, 64), "invalid occurrence width"
    var hit: Int
    if index < 0:
        hit = _occurrence[width, fold_ascii, True](data, pattern, -(index + 1))
    else:
        hit = _occurrence[width, fold_ascii, False](data, pattern, index)
    if hit < 0:
        return _copy_input(data)
    var outp = List[UInt8](capacity=len(data) - len(pattern))
    outp.extend(data[:hit])
    outp.extend(data[hit + len(pattern) :])
    return outp^


def join_bytes_if(
    fields: ImmSpan[List[UInt8], _],
    separator: ImmSpan[UInt8, _],
    accept: Some[def(List[UInt8]) -> Bool],
) raises TextError -> List[UInt8]:
    """Join accepted fields, calling accept exactly once each in order.

    Accepted empty fields delimit gaps too. Read borrowed fields and
    separator without mutation. Check total length after selection.
    O(1+fields+output) work excluding callbacks, O(accepted) scratch
    and an independent output list. No references escape.
    """
    var selected = List[Int]()
    for i in range(len(fields)):
        if accept(fields[i]):
            selected.append(i)
    var total = _join_length(
        len(selected),
        len(separator),
        lambda i {fields, selected}: len(fields[selected[i]]),
    )
    var result = List[UInt8](capacity=total)
    for j in range(len(selected)):
        if j:
            result.extend(separator)
        result.extend(Span(fields[selected[j]]))
    return result^
