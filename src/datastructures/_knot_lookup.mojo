"""Shared SIMD lookup on a checked increasing Float64 axis."""


@inline(.always)
def _read[
    width: SIMDLength
](data: List[Float64], index: SIMD[.int, width]) -> SIMD[.float64, width]:
    comptime if width == 1:
        return data[index[0]]
    else:
        # SAFETY: every lane is a validated segment endpoint.
        return data.unsafe_ptr().unsafe_gather[width=width](index)


def _intervals[
    width: SIMDLength
](x: List[Float64], group: SIMD[.float64, width]) -> SIMD[.int, width]:
    # x has at least two elements, all queries lie in its closed
    # domain. Each lane maintains x[lo] <= q <= x[hi]. A bracket of
    # length one remains unchanged. Interior ties choose the right.
    var lo = SIMD[.int, width](0)
    var hi = SIMD[.int, width](len(x) - 1)
    while (hi - lo).gt(1).reduce_or():
        var mid = lo + ((hi - lo) >> 1)
        var move = _read(x, mid).le(group)
        lo = move.select(mid, lo)
        hi = move.select(hi, mid)
    return lo
