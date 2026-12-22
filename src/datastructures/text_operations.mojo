"""Byte-oriented ASCII transformations. See docs/text-operations.md."""

from std.collections import ImmSpan, MutSpan


def _case_byte[upper: Bool](value: UInt8) -> UInt8:
    comptime start = UInt8(97 if upper else 65)
    if start <= value and value < start + 26:
        return value ^ 32
    return value


def _case_block[
    upper: Bool, width: Int
](block: SIMD[.uint8, width]) -> SIMD[.uint8, width]:
    comptime start = UInt8(97 if upper else 65)
    var letter = block.ge(start) & block.lt(start + 26)
    return letter.select(block ^ 32, block)


def _case_inplace[upper: Bool, width: Int](data: MutSpan[UInt8, _]):
    comptime assert width > 0 and (width & (width - 1)) == 0
    var i = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        while len(data) - i >= width:
            # SAFETY: [i, i+width) is live. Load before overwriting,
            # with only byte alignment required.
            var block = ptr.unsafe_load[width=width](i)
            ptr.unsafe_store[width=width](i, _case_block[upper, width](block))
            i += width
    while i < len(data):
        data[i] = _case_byte[upper](data[i])
        i += 1


def _case_copy[upper: Bool, width: Int](data: ImmSpan[UInt8, _]) -> List[UInt8]:
    comptime assert width > 0 and (width & (width - 1)) == 0
    # SAFETY: the loops initialize every byte once before returning.
    # No read of uninitialized bytes, aliasing with input or raising path.
    var result = List[UInt8](unsafe_uninit_length=len(data))
    var dst = result.unsafe_ptr()
    var i = 0
    comptime if width > 1:
        while len(data) - i >= width:
            var block = data.unsafe_ptr().unsafe_load[width=width](i)
            dst.unsafe_store[width=width](i, _case_block[upper, width](block))
            i += width
    while i < len(data):
        dst.unsafe_store(i, _case_byte[upper](data[i]))
        i += 1
    return result^


def ascii_lower_inplace[width: Int = 1](data: MutSpan[UInt8, _]):
    """Lowercase only ASCII A through Z. All other bytes are unchanged.

    Empty is a no-op. No allocation, resizing or escaping references.
    O(n+1) time and O(1) scratch for fixed power-of-two width.
    """
    _case_inplace[False, width](data)


def ascii_upper_inplace[width: Int = 1](data: MutSpan[UInt8, _]):
    """Uppercase only ASCII a through z. All other bytes are unchanged.

    Empty is a no-op. No allocation, resizing or escaping references.
    O(n+1) time and O(1) scratch for fixed power-of-two width.
    """
    _case_inplace[True, width](data)


def ascii_lower[width: Int = 1](data: ImmSpan[UInt8, _]) -> List[UInt8]:
    """Own n lowercased ASCII bytes, possibly empty. Preserve all other bytes.

    Borrow without mutation. O(n+1) time, O(1) extra space at fixed
    power-of-two width.
    """
    return _case_copy[False, width](data)


def ascii_upper[width: Int = 1](data: ImmSpan[UInt8, _]) -> List[UInt8]:
    """Own n uppercased ASCII bytes, possibly empty. Preserve all other bytes.

    Borrow without mutation. O(n+1) time, O(1) extra space at fixed
    power-of-two width.
    """
    return _case_copy[True, width](data)


enum TextError(Equatable, ImplicitlyCopyable, Writable):
    """The result size is not representable as a nonnegative Int."""

    case size_overflow


def _join_length(
    count: Int, separator: Int, length: Some[def(Int) -> Int]
) raises TextError -> Int:
    """Preflight nonnegative field and separator lengths without allocation."""
    if count == 0:
        return 0
    var gaps = count - 1
    if gaps and separator > Int.max // gaps:
        raise TextError.size_overflow
    var total = gaps * separator
    for i in range(count):
        var size = length(i)
        if size > Int.max - total:
            raise TextError.size_overflow
        total += size
    return total


def _join_buffer[
    T: Sized
](fields: ImmSpan[T, _], separator: ImmSpan[UInt8, _]) raises TextError -> List[
    UInt8
]:
    var total = _join_length(
        len(fields), len(separator), lambda i {fields}: len(fields[i])
    )
    return List[UInt8](capacity=total)


def join_bytes(
    fields: ImmSpan[List[UInt8], _], separator: ImmSpan[UInt8, _]
) raises TextError -> List[UInt8]:
    """Own the concatenation with one separator between consecutive fields.

    No fields give empty output. A single field gives an independent copy.
    Empty fields still delimit gaps. Borrow all sources without mutation.
    Reject Int size overflow before allocation. For f fields and b result
    bytes use O(f+b+1) time, b bytes of output and O(1) scratch.
    """
    var result = _join_buffer(fields, separator)
    for i in range(len(fields)):
        if i:
            result.extend(separator)
        result.extend(Span(fields[i]))
    return result^


def join_bytes(
    fields: ImmSpan[ImmSpan[UInt8, _], _], separator: ImmSpan[UInt8, _]
) raises TextError -> List[UInt8]:
    """As join_bytes for borrowed fields. Overlapping slices are allowed."""
    var result = _join_buffer(fields, separator)
    for i in range(len(fields)):
        if i:
            result.extend(separator)
        result.extend(fields[i])
    return result^


def _ascii_edge[
    suffix: Bool, width: Int = 1
](data: ImmSpan[UInt8, _], part: ImmSpan[UInt8, _]) -> Tuple[Bool, Int]:
    """Return whether the edge agrees and the number of byte pairs read."""
    var n = len(part)
    if n > len(data):
        return False, 0
    comptime assert width > 0 and (width & (width - 1)) == 0
    var offset = len(data) - n if suffix else 0
    var i = 0
    comptime if width > 1:
        while n - i >= width:
            # SAFETY: n <= len(data). Both complete blocks are in range,
            # even at the last possible suffix offset. Byte alignment suffices.
            var a = data.unsafe_ptr().unsafe_load[width=width](offset + i)
            var b = part.unsafe_ptr().unsafe_load[width=width](i)
            i += width
            if _case_block[False, width](a) != _case_block[False, width](b):
                return False, i
    while i < n:
        if _case_byte[False](data[offset + i]) != _case_byte[False](part[i]):
            return False, i + 1
        i += 1
    return True, n


def ascii_starts_with_ignore_case[
    width: Int = 1
](data: ImmSpan[UInt8, _], prefix: ImmSpan[UInt8, _]) -> Bool:
    """Compare the leading bytes ignoring ASCII letter case only.

    Empty prefix always matches. An overlong prefix fails in O(1).
    Otherwise O(len(prefix)+1) time and O(1) space. Read-only, no allocation
    or escaping references. The inputs may overlap. Use a fixed power-of-two
    width to compare complete blocks before the scalar tail.
    """
    return _ascii_edge[False, width](data, prefix)[0]


def ascii_ends_with_ignore_case[
    width: Int = 1
](data: ImmSpan[UInt8, _], suffix: ImmSpan[UInt8, _]) -> Bool:
    """Compare the trailing bytes ignoring ASCII letter case only.

    Empty suffix always matches. An overlong suffix fails in O(1).
    Otherwise O(len(suffix)+1) time and O(1) space. Read-only, no allocation
    or escaping references. The inputs may overlap. Use a fixed power-of-two
    width to compare complete blocks before the scalar tail.
    """
    return _ascii_edge[True, width](data, suffix)[0]
