"""Borrow subspans with matching bytes removed from one or both ends."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.collections import ImmSpan
from std.memory import pack_bits
from std.sys import Endian


trait BytePredicate:
    """A pure, lane-independent test with constant cost for fixed width."""

    @staticmethod
    def matches[
        width: Int
    ](c: SIMD[DType.uint8, width]) -> SIMD[DType.bool, width]:
        """Classify each byte exactly as in the one-lane invocation."""
        ...


struct ASCIIWhitespace(BytePredicate):
    """Match the six ASCII bytes HT, LF, VT, FF, CR and space."""

    @staticmethod
    def matches[
        width: Int
    ](c: SIMD[DType.uint8, width]) -> SIMD[DType.bool, width]:
        """Test each lane independently in O(width) work."""
        return (c - 9).lt(5) | c.eq(32)


def _edge[
    width: Int, P: BytePredicate, reverse: Bool
](data: ImmSpan[UInt8, _]) -> Int:
    comptime assert width in (
        1,
        8,
        16,
        32,
        64,
    ), "trim width must be 1, 8, 16, 32 or 64"
    var n = len(data)
    var count = 0
    comptime if width > 1:
        var ptr = data.unsafe_ptr()
        while n - count >= width:
            var i = n - count - width if reverse else count
            # SAFETY: the entire group lies in the span. Only byte
            # alignment is required, including at the right boundary.
            var group = ptr.unsafe_load[width=width](i)
            var remaining = ~P.matches[width](group)
            comptime if Endian.native() == Endian.little:
                var bits = UInt64(pack_bits(remaining))
                if bits:
                    comptime if reverse:
                        var offset = Int(count_leading_zeros(bits)) - (
                            64 - width
                        )
                        return count + offset
                    else:
                        return count + Int(count_trailing_zeros(bits))
            else:
                if remaining.reduce_or():
                    break
            count += width
    while count < n:
        var i = n - count - 1 if reverse else count
        if not P.matches[1](data[i]):
            break
        count += 1
    return count


def trim_ascii_left[
    mutable: Bool,
    origin: Origin[mut=mutable],
    //,
    width: Int = 1,
    P: BytePredicate = ASCIIWhitespace,
](data: Span[UInt8, origin]) -> Span[UInt8, origin]:
    """Borrow data without leading matches, preserving origin and mutability.

    No writes or allocation. Empty or all-matching input gives an empty
    view. O(n) worst-case work and O(1) scratch with fixed SIMD width.
    """
    return data[_edge[width, P, False](data) :]


def trim_ascii_right[
    mutable: Bool,
    origin: Origin[mut=mutable],
    //,
    width: Int = 1,
    P: BytePredicate = ASCIIWhitespace,
](data: Span[UInt8, origin]) -> Span[UInt8, origin]:
    """Borrow data without trailing matches, preserving origin and mutability.

    No writes or allocation. Empty or all-matching input gives an empty
    view. O(n) worst-case work and O(1) scratch with fixed SIMD width.
    """
    return data[: len(data) - _edge[width, P, True](data)]


def trim_ascii[
    mutable: Bool,
    origin: Origin[mut=mutable],
    //,
    width: Int = 1,
    P: BytePredicate = ASCIIWhitespace,
](data: Span[UInt8, origin]) -> Span[UInt8, origin]:
    """Borrow the interior after stripping matching bytes from both edges.

    Default to ASCII whitespace. Leave internal matches untouched. Return
    an empty view for empty or all-matching input. No writes or allocation.
    Preserve the input origin and mutability, including the owner's lifetime
    and invalidation rules. O(n) worst-case work, O(1) scratch at fixed width.
    """
    var left = _edge[width, P, False](data)
    var right = _edge[width, P, True](data[left:])
    return data[left : len(data) - right]
