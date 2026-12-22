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
