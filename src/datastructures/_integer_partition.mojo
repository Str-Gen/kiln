"""In-place three-way partition of ordinary Int keys for selection."""

from std.collections import MutSpan
from std.sys import compressed_store


@inline(.always)
def _place_block[
    width: SIMDLength
](
    block: SIMD[.int, width],
    pivot: Int,
    dst: MutPointer[Int, _],
    mut lo: Int,
    mut hi: Int,
):
    """Emit the strict keys of a block into a gap of at least width slots."""
    var smaller = block.lt(SIMD[.int, width](pivot))
    var greater = block.gt(SIMD[.int, width](pivot))
    # SAFETY: Each lane commits at most one element. During streaming
    # both ends have at least width free slots before any unread data.
    # After streaming, the entire gap is available.
    comptime if width <= 4:
        # Only advance the matching cursor. The other store is disposable.
        comptime for j in range(width):
            dst.unsafe_store(lo, block[j])
            dst.unsafe_store(hi - 1, block[j])
            lo += Int(smaller[j])
            hi -= Int(greater[j])
    else:
        var left_count = Int(smaller.cast[.int]().reduce_add())
        var right_count = Int(greater.cast[.int]().reduce_add())
        hi -= right_count
        compressed_store(block, dst.unsafe_offset(lo), smaller)
        compressed_store(block, dst.unsafe_offset(hi), greater)
        lo += left_count


def _integer_partition[
    width: Int
](values: MutSpan[Int, _], index: Int) -> Tuple[Int, Int]:
    """Partition at a valid index in at least two vectors of Int values."""
    var n = len(values)
    debug_assert(n // width >= 2)
    var pivot = values[index]
    var ptr = values.unsafe_ptr()
    # SAFETY: Preserve two complete disjoint blocks before writing.
    # Subsequent loads use scalar alignment and stay within [left,right).
    var first = ptr.unsafe_load[width=width](0)
    var last = ptr.unsafe_load[width=width](n - width)
    var left = width
    var right = n - width
    var lo = 0
    var hi = n
    while right - left >= width:
        # (left-lo)+(hi-right) >= 2*width. Read from the side that
        # needs more space, so either end can receive a whole block.
        var block: SIMD[.int, width]
        if left - lo < width:
            block = ptr.unsafe_load[width=width](left)
            left += width
        else:
            right -= width
            block = ptr.unsafe_load[width=width](right)
        _place_block(block, pivot, ptr, lo, hi)
    while left < right:
        var x: Int
        if left == lo:
            x = values[left]
            left += 1
        else:
            right -= 1
            x = values[right]
        if x < pivot:
            values[lo] = x
            lo += 1
        elif x > pivot:
            hi -= 1
            values[hi] = x
    _place_block(first, pivot, ptr, lo, hi)
    _place_block(last, pivot, ptr, lo, hi)
    # Only ordinary integers may recreate equal keys from the pivot.
    for i in range(lo, hi):
        values[i] = pivot
    return (lo, hi)
