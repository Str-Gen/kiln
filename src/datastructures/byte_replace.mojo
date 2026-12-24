"""Owned nonoverlapping byte replacement."""

from std.collections import ImmSpan
from .text_operations import TextError
from .boyer_moore import BoyerMoorePattern, _ShortMatches, _short


def _replace_size(n: Int, m: Int, r: Int, k: Int) raises TextError -> Int:
    # Matches are disjoint, so k*m<=n. Check growth before multiplying.
    var retained = n - k * m
    if k and r > (Int.max - retained) // k:
        raise TextError.size_overflow
    return retained + k * r


def _copy_input(data: ImmSpan[UInt8, _]) -> List[UInt8]:
    var out = List[UInt8](capacity=len(data))
    out.extend(data)
    return out^


def _substitute[
    width: Int
](data: ImmSpan[UInt8, _], before: UInt8, after: UInt8) -> List[UInt8]:
    var out = List[UInt8](length=len(data), fill=0)
    var i = 0
    comptime if width > 1:
        var src = data.unsafe_ptr()
        var dest = out.unsafe_ptr()
        var new = SIMD[.uint8, width](after)
        while i <= len(data) - width:
            # SAFETY: [i,i+width) fits both disjoint live byte spans.
            var x = src.unsafe_load[width=width](i)
            dest.unsafe_store[width=width](i, x.eq(before).select(new, x))
            i += width
    while i < len(data):
        out[i] = after if data[i] == before else data[i]
        i += 1
    return out^


@inline(.always)
def _next[
    width: Int
](
    data: ImmSpan[UInt8, _],
    pattern: BoyerMoorePattern,
    start: Int,
    mut scan: _ShortMatches,
) -> Optional[Int]:
    if _short[width](len(pattern)):
        return scan.next[width](data, Span(pattern._forward._pattern), start)
    return pattern.find_first[width](data, start)


def replace_bytes[
    width: Int = 1
](
    data: ImmSpan[UInt8, _],
    pattern: BoyerMoorePattern,
    replacement: ImmSpan[UInt8, _],
) raises TextError -> List[UInt8]:
    """Return a fresh list replacing leftmost nonoverlapping matches.

    Borrow all inputs without mutation. Spans may overlap. Never scan
    inserted bytes. Empty and absent patterns produce an independent
    copy. Empty replacement deletes matches. Reject output lengths
    above Int.max before allocating output. For n input and z output
    bytes, O(n+z+1) worst-case work and O(1) scratch with the compiled
    pattern. Width is 1, 8, 16, 32 or 64.
    """
    var m = len(pattern)
    if not m or m > len(data):
        return _copy_input(data)
    if m == 1 and len(replacement) == 1:
        return _substitute[width](
            data, pattern._forward._pattern[0], replacement[0]
        )
    var start = 0
    var count = 0
    var scan = _ShortMatches(0, 0)
    while start <= len(data) - m:
        guard case .some(i) = _next[width](data, pattern, start, scan) else:
            break
        count += 1
        start = i + m
    if not count:
        return _copy_input(data)
    var size = _replace_size(len(data), m, len(replacement), count)
    var output = List[UInt8](capacity=size)
    start = 0
    scan = _ShortMatches(0, 0)
    for _ in range(count):
        # The same immutable input and pattern gave exactly count hits.
        var i = _next[width](data, pattern, start, scan).value()
        output.extend(data[start:i])
        output.extend(replacement)
        start = i + m
    output.extend(data[start:])
    return output^


def replace_bytes[
    width: Int = 1
](
    data: ImmSpan[UInt8, _],
    pattern: ImmSpan[UInt8, _],
    replacement: ImmSpan[UInt8, _],
) raises TextError -> List[UInt8]:
    """Compile and replace using the same rules as the pattern overload.

    Empty patterns or inputs give a fresh unchanged copy. Borrow the
    possibly overlapping spans without mutation. For m pattern bytes
    use O(n+m+z+256) work and O(m+256) temporary space plus the result.
    Reject Int size overflow before allocating the output.
    """
    if not len(pattern) or len(pattern) > len(data):
        return _copy_input(data)
    if len(pattern) == 1 and len(replacement) == 1:
        return _substitute[width](data, pattern[0], replacement[0])
    var compiled = BoyerMoorePattern(pattern)
    return replace_bytes[width](data, compiled, replacement)
