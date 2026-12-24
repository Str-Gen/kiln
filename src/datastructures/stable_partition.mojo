"""Stable partition of arbitrary movable records and independent SIMD lanes."""

from std.collections import ImmSpan, MutSpan
from std.sys import CompilationTarget, compressed_store, simd_width_of, size_of
from .permutation import _apply_destinations


def _group_side[
    T: Movable
](
    values: MutSpan[T, _],
    selected: Some[def(T) -> Bool],
    matches_first: Bool,
    mut destinations: List[Int],
) -> Int:
    """Stably partition one side and return its first group length."""
    destinations.clear()
    var leading = 0
    var trailing = 0
    for i in range(len(values)):
        if selected(values[i]) == matches_first:
            destinations.append(leading)
            leading += 1
        else:
            # Encode the rank in the second group until its base is known.
            destinations.append(~trailing)
            trailing += 1

    if leading and trailing:
        for i in range(len(values)):
            if destinations[i] < 0:
                destinations[i] = leading + ~destinations[i]
        _apply_destinations(values, destinations)
    return leading


def stable_partition[
    T: Movable
](values: MutSpan[T, _], selected: Some[def(T) -> Bool]) -> Int:
    """Move selected items before all others and return the split index.

    Call selected once per item from left to right before moving any.
    Preserve both relative orders and the items themselves. Positions
    can change. No copies or retained references. Empty gives zero.
    O(n+1) worst-case work plus n predicate calls and fewer than n
    swaps for nonempty input, using n scratch indices.
    """
    var scratch = List[Int](capacity=len(values))
    return _group_side(values, selected, True, scratch)


trait LanePredicate:
    """A pure lane-independent test on scalar numbers of the given dtype."""

    comptime dtype: DType

    def matches[
        width: Int
    ](self, x: SIMD[Self.dtype, width]) -> SIMD[.bool, width]:
        """Classify each lane as in width one. Use O(width) work."""
        ...


def _begin_rejects[
    dtype: DType
](values: ImmSpan[Scalar[dtype], _], lo: Int, end: Int) -> List[Scalar[dtype]]:
    # No record has moved yet. The initial rejected interval [lo,end)
    # will be overwritten by later matches, so preserve it first.
    var rejected = List[Scalar[dtype]](capacity=len(values) - lo)
    rejected.extend(values[lo:end])
    rejected.resize(len(values) - lo, 0)
    return rejected^


def stable_partition[
    dtype: DType, P: LanePredicate, //, width: Int = simd_width_of[dtype]()
](values: MutSpan[Scalar[dtype], _], selected: P) -> Int:
    """Stably group matching lanes first and return their count.

    Read each value once for classification. Use one call per full
    vector and one per tail scalar. Width defaults to the target
    lane count and must be a power of two in
    [1,64]. Empty gives zero. Positions can change. No retained references.
    Worst-case O(n+1) work with at most n scratch scalars and O(width)
    registers. Defer allocation while groups are all kept then all rejected.
    """
    comptime assert (
        P.dtype == dtype
    ), "partition predicate dtype must match the input"
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid partition width"
    var n = len(values)
    var rejected = List[Scalar[dtype]]()
    var lo = 0
    var i = 0
    var dst = values.unsafe_ptr()
    comptime if width > 1:
        while n - i >= width:
            # SAFETY: the complete block is live and preserved before
            # any store. The two cursors are at lo and i-lo, both <= i.
            var x = dst.unsafe_load[width=width](i)
            var keep = selected.matches[width](rebind[SIMD[P.dtype, width]](x))
            # Until scratch is needed, [0,lo) are matches and [lo,i)
            # are rejects still in their original positions.
            if not len(rejected):
                if not keep.reduce_or():
                    i += width
                    continue
                if lo == i and keep.reduce_and():
                    i += width
                    lo = i
                    continue
                rejected = _begin_rejects(values, lo, i)
            # SAFETY: the live suffix at first allocation included this
            # block and every earlier reject. No store reaches past it.
            var buf = rejected.unsafe_ptr()
            comptime if width > 16 or (
                CompilationTarget.has_avx512f()
                and size_of[Scalar[dtype]]() in (4, 8)
            ):
                compressed_store(x, dst.unsafe_offset(lo), keep)
                compressed_store(x, buf.unsafe_offset(i - lo), ~keep)
                lo += Int(keep.cast[.int]().reduce_add())
            else:
                # The two cursors advance by one slot in total. The
                # unused speculative store is overwritten or ignored.
                comptime for lane in range(width):
                    dst.unsafe_store(lo, x[lane])
                    buf.unsafe_store(i + lane - lo, x[lane])
                    lo += Int(keep[lane])
            i += width
    while i < n:
        var value = values[i]
        var keep = selected.matches[1](rebind[Scalar[P.dtype]](value))
        if not len(rejected):
            if not keep:
                i += 1
                continue
            if lo == i:
                i += 1
                lo = i
                continue
            rejected = _begin_rejects(values, lo, i)
        # Speculate at both cursors as above. The next accepted item
        # or the final copy will replace a discarded store.
        values[lo] = value
        rejected[i - lo] = value
        lo += Int(keep)
        i += 1
    if not len(rejected):
        return lo
    var buf = rejected.unsafe_ptr()
    i = 0
    comptime if width > 1:
        while n - lo - i >= width:
            # SAFETY: the rejected prefix contains exactly n-lo values,
            # and [lo,n) has precisely enough room for them.
            var x = buf.unsafe_load[width=width](i)
            dst.unsafe_store[width=width](lo + i, x)
            i += width
    while i < n - lo:
        values[lo + i] = rejected[i]
        i += 1
    return lo
