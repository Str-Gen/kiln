"""Owned nonoverlapping byte replacement."""

from std.collections import ImmSpan
from std.memory import unsafe_memcpy
from .text_operations import TextError
from .boyer_moore import BoyerMoorePattern, _ShortMatches, _short


def _replace_size(n: Int, m: Int, r: Int, k: Int) raises TextError -> Int:
    # Matches are disjoint, so k*m<=n. Check growth before multiplying.
    var retained = n - k * m
    if k and r > (Int.max - retained) // k:
        raise TextError.size_overflow
    return retained + k * r


@inline(.always)
def _copy_input(data: ImmSpan[UInt8, _]) -> List[UInt8]:
    var out = List[UInt8](capacity=len(data))
    out.extend(data)
    return out^


def _substitute[
    width: Int
](data: ImmSpan[UInt8, _], before: UInt8, after: UInt8) -> List[UInt8]:
    # SAFETY: the two loops below initialize the entire fresh
    # buffer without reading it or raising.
    var out = List[UInt8](unsafe_uninit_length=len(data))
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
        out.unsafe_ptr().unsafe_store(
            i, after if data[i] == before else data[i]
        )
        i += 1
    return out^


def _replace_matches(
    data: ImmSpan[UInt8, _],
    m: Int,
    replacement: ImmSpan[UInt8, _],
    find: Some[def(Int, mut _ShortMatches) -> Optional[Int]],
) raises TextError -> List[UInt8]:
    var start = 0
    var count = 0
    var scan = _ShortMatches(0, 0)
    while start <= len(data) - m:
        guard case .some(i) = find(start, scan) else:
            break
        count += 1
        start = i + m
    if not count:
        return _copy_input(data)
    var size = _replace_size(len(data), m, len(replacement), count)
    # SAFETY: the second deterministic pass emits n-count*m byte gaps
    # and count copies of the replacement. Their lengths sum to size.
    # No operation raises or reads from the disjoint output buffer.
    var output = List[UInt8](unsafe_uninit_length=size)
    var ptr = output.unsafe_ptr()
    var offset = 0

    @inline(.always)
    def write(src: ImmSpan[UInt8, _]) {ptr, mut offset}:
        var n = len(src)
        if n:
            unsafe_memcpy(
                dest=ptr.unsafe_offset(offset), src=src.unsafe_ptr(), count=n
            )
            offset += n

    start = 0
    scan = _ShortMatches(0, 0)
    for _ in range(count):
        # The same immutable input and pattern gave exactly count hits.
        var i = find(start, scan).value()
        write(data[start:i])
        write(replacement)
        start = i + m
    write(data[start:])
    return output^


def _replace_short[
    width: Int
](
    data: ImmSpan[UInt8, _],
    pattern: ImmSpan[UInt8, _],
    replacement: ImmSpan[UInt8, _],
) raises TextError -> List[UInt8]:
    def find(
        start: Int, mut scan: _ShortMatches
    ) {data, pattern} -> Optional[Int]:
        return scan.next[width](data, pattern, start)

    return _replace_matches(data, len(pattern), replacement, find)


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
    if _short[width](m):
        return _replace_short[width](
            data, Span(pattern._forward._pattern), replacement
        )

    def find(
        start: Int, mut scan: _ShortMatches
    ) {data, pattern} -> Optional[Int]:
        return pattern.find_first[width](data, start)

    return _replace_matches(data, m, replacement, find)


def replace_bytes[
    width: Int = 1
](
    data: ImmSpan[UInt8, _],
    pattern: ImmSpan[UInt8, _],
    replacement: ImmSpan[UInt8, _],
) raises TextError -> List[UInt8]:
    """Replace directly up to eight bytes, compiling longer patterns.

    Empty patterns or inputs give a fresh unchanged copy. Borrow the
    possibly overlapping spans without mutation. For m pattern bytes
    use O(n+m+z+256) work and O(m+256) temporary space plus the result.
    Patterns of at most eight bytes need O(1) scratch.
    Reject Int size overflow before allocating the output.
    """
    if not len(pattern) or len(pattern) > len(data):
        return _copy_input(data)
    if len(pattern) == 1 and len(replacement) == 1:
        return _substitute[width](data, pattern[0], replacement[0])
    # Shift tables are unnecessary when the bounded short scan
    # already checks every eligible start. This also covers width one.
    if len(pattern) <= 8:
        return _replace_short[width](data, pattern, replacement)
    var compiled = BoyerMoorePattern(pattern)
    return replace_bytes[width](data, compiled, replacement)
