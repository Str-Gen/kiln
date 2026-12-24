"""Stable two-span merge to owned output."""

from std.collections import Array, ImmSpan
from .bounds import _ascending


def merge_sorted[
    T: Copyable & Deinitable
](
    left: ImmSpan[T, _],
    right: ImmSpan[T, _],
    less: Some[def(T, T) -> Bool],
) -> List[T]:
    """Merge spans sorted by the same strict weak order, left first on ties.

    The spans can overlap. Keep both inputs unchanged and copy all
    records, including duplicates. An empty side adds no records.
    Require that n+m records fit in a List. O(n+m+1) worst-case work
    plus exactly n+m copies and at most max(0,n+m-1) comparisons.
    Use O(1) scratch beyond the owned output.
    """
    var out = List[T](capacity=len(left) + len(right))
    var i = 0
    var j = 0
    while i < len(left) and j < len(right):
        if less(right[j], left[i]):
            out.append(right[j].copy())
            j += 1
        else:
            out.append(left[i].copy())
            i += 1
    out.extend(left[i:])
    out.extend(right[j:])
    return out^


def merge_sorted[
    T: Copyable & Deinitable & Comparable
](left: ImmSpan[T, _], right: ImmSpan[T, _]) -> List[T]:
    """As merge_sorted with the strict weak order < for both inputs."""
    return merge_sorted(left, right, _ascending[T])


def _zip_order[width: Int, high: Bool]() -> Array[SIMDLength, width]:
    var mask = Array[SIMDLength, width](fill=0)
    for k in range(width):
        mask[k] = (k % 2) * width + k // 2 + (width // 2 if high else 0)
    return mask^


@inline(.always)
def _zip_store[
    dtype: DType, width: SIMDLength
](
    a: SIMD[dtype, width],
    b: SIMD[dtype, width],
    dst: MutPointer[Scalar[dtype], _],
    pos: Int,
):
    # SAFETY: the caller proved two full groups remain in the output.
    dst.unsafe_store[width=width](
        pos, a.shuffle[mask=_zip_order[width, False]()](b)
    )
    dst.unsafe_store[width=width](
        pos + width, a.shuffle[mask=_zip_order[width, True]()](b)
    )


def merge_sorted[
    dtype: DType, //, width: Int
](left: ImmSpan[Scalar[dtype], _], right: ImmSpan[Scalar[dtype], _]) -> List[
    Scalar[dtype]
]:
    """Stable numeric merge with explicit block width, no NaNs.

    Require ascending inputs and representable combined storage as
    above. Inputs may overlap and stay unchanged. Empty gives the
    other side copied. Preserve left ties including signed zero.
    Worst-case O(n+m+1) work and O(width) scratch in addition to
    n+m output slots. Width is a power of two in [1,64].
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid merge width"
    var n = len(left)
    var m = len(right)
    # SAFETY: initialize exactly the prefix i+j after each iteration,
    # then write the surviving suffix. No raising operations or early
    # returns before all scalar slots are initialized.
    var result = List[Scalar[dtype]](unsafe_uninit_length=n + m)
    var out = result.unsafe_ptr()
    var i = 0
    var j = 0
    var a = left.unsafe_ptr()
    var b = right.unsafe_ptr()
    comptime if width > 1:
        while n - i >= width and m - j >= width:
            # SAFETY: each span has a complete group and at least
            # 2*width slots remain in the result. Use scalar alignment.
            if left[i + width - 1] <= right[j]:
                out.unsafe_store[width=width](
                    i + j, a.unsafe_load[width=width](i)
                )
                i += width
                continue
            if right[j + width - 1] < left[i]:
                out.unsafe_store[width=width](
                    i + j, b.unsafe_load[width=width](j)
                )
                j += width
                continue
            if n - i > width and m - j > width:
                # The one-slot lookahead also proves that the last
                # interleaved record precedes both remaining heads.
                var x = a.unsafe_load[width=width](i)
                var y = b.unsafe_load[width=width](j)
                if (
                    x.le(y) & y.lt(a.unsafe_load[width=width](i + 1))
                ).reduce_and():
                    _zip_store(x, y, out, i + j)
                    i += width
                    j += width
                    continue
                if (
                    y.lt(x) & x.le(b.unsafe_load[width=width](j + 1))
                ).reduce_and():
                    _zip_store(y, x, out, i + j)
                    i += width
                    j += width
                    continue
            # Amortize the two block checks even on irregular inputs.
            for _ in range(width):
                var take_right = right[j] < left[i]
                out.unsafe_store(i + j, right[j] if take_right else left[i])
                i += Int(not take_right)
                j += Int(take_right)
    while i < n and j < m:
        # SAFETY: both heads are live and i+j is the next fresh slot.
        var take_right = right[j] < left[i]
        out.unsafe_store(i + j, right[j] if take_right else left[i])
        i += Int(not take_right)
        j += Int(take_right)
    # SAFETY: at most one suffix is nonempty. The length of that
    # suffix equals the number of uninitialized slots.
    while i < n:
        out.unsafe_store(i + j, left[i])
        i += 1
    while j < m:
        out.unsafe_store(i + j, right[j])
        j += 1
    return result^
