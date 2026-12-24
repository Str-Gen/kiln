"""Stable byte passes and cycle application for numeric projections."""

from std.collections import ImmSpan, MutSpan


def _radix_pass[
    bits: DType
](
    normalized: ImmSpan[Scalar[bits], _],
    order: ImmSpan[Int, _],
    target: MutSpan[Int, _],
    p: Int,
):
    # order is a permutation of all key indices. Target has the same
    # length, is disjoint and p is a valid zero-based byte position.
    comptime assert bits == .uint32 or bits == .uint64
    var cursor = Array[Int, 256](fill=0)
    var shift = Scalar[bits](8 * p)
    for k in normalized:
        cursor[Int((k >> shift) & 255)] += 1
    var total = 0
    for i in range(256):
        var count = cursor[i]
        cursor[i] = total
        total += count
    for index in order:
        var digit = Int((normalized[index] >> shift) & 255)
        target[cursor[digit]] = index
        cursor[digit] += 1


def _apply_sources[T: Movable](values: MutSpan[T, _], mut order: List[Int]):
    """Consume a validated gather permutation of equal length."""
    var n = len(values)
    # Destination i needs source order[i]. Rotate each cycle forward,
    # marking fixed slots with their own index so they are not revisited.
    for i in range(n):
        var at = i
        while order[at] != i:
            var j = order[at]
            # SAFETY: the two disjoint live slots are in this unvisited
            # permutation cycle. Its last edge returns to i.
            values.unsafe_swap_elements(at, j)
            order[at] = at
            at = j
        order[at] = at
