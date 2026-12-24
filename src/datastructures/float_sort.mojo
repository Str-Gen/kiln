"""Stable radix sorting of binary32 and binary64 values or projected keys."""

from std.collections import ImmSpan, MutSpan
from std.memory import bitcast
from std.sys import bit_width_of, simd_width_of
from ._radix import _apply_sources, _radix_pass


comptime _Word[
    dtype: DType
] = DType.uint32 if dtype == .float32 else DType.uint64


@inline(.always)
def _normalize[
    dtype: DType, w: SIMDLength
](x: SIMD[dtype, w]) -> SIMD[_Word[dtype], w]:
    comptime V = SIMD[_Word[dtype], w]
    var sign: V
    var infinity: V
    comptime if dtype == .float32:
        sign = V(0x80000000)
        infinity = V(0x7F800000)
    else:
        sign = V(0x8000000000000000)
        infinity = V(0x7FF0000000000000)
    var bits = bitcast[_Word[dtype]](x)
    var magnitude = bits & ~sign
    # Positive encodings increase with value, negative encodings
    # decrease. Move nonnegative numbers above all negative ones.
    var ordered = bits.ge(sign).select(~bits, bits ^ sign)
    ordered = magnitude.eq(0).select(sign, ordered)
    return magnitude.gt(infinity).select(~V(0), ordered)


def _order[
    dtype: DType, //, width: Int
](values: ImmSpan[Scalar[dtype], _]) -> List[Int]:
    comptime assert (
        dtype == .float32 or dtype == .float64
    ), "float_sort requires Float32 or Float64"
    comptime assert width in (1, 2, 4, 8, 16), "invalid float radix width"
    comptime bits = _Word[dtype]
    var n = len(values)
    var keys = List[Scalar[bits]](length=n, fill=0)
    var i = 0
    comptime if width > 1:
        var src = values.unsafe_ptr()
        var dest = keys.unsafe_ptr()
        while n - i >= width:
            # SAFETY: n live inputs and outputs, no extra alignment.
            var group = src.unsafe_load[width=width](i)
            dest.unsafe_store[width=width](i, _normalize(group))
            i += width
    while i < n:
        keys[i] = _normalize(values[i])
        i += 1
    # Adjacent comparisons detect sorted data. A digit identical
    # in every key would contribute an identity pass.
    var changed = Scalar[bits](0)
    var sorted = True
    i = 1
    comptime if width > 1:
        var diff = SIMD[bits, width](0)
        var desc = SIMD[.bool, width](fill=False)
        var ptr = keys.unsafe_ptr()
        while n - i >= width:
            # SAFETY: i >= 1 and both shifted groups end within n.
            var a = ptr.unsafe_load[width=width](i - 1)
            var b = ptr.unsafe_load[width=width](i)
            diff |= a ^ b
            desc |= a.gt(b)
            i += width
        changed = diff.reduce_or()
        sorted = not desc.reduce_or()
    while i < n:
        changed |= keys[i - 1] ^ keys[i]
        sorted &= keys[i - 1] <= keys[i]
        i += 1
    # An empty order denotes identity and avoids allocating index
    # buffers or touching records on an already sorted input.
    if sorted:
        return List[Int]()
    var order = List[Int](length=n, fill=0)
    for j in range(n):
        order[j] = j
    if n <= 16:
        for j in range(1, n):
            var pos = j
            while pos > 0 and keys[j] < keys[order[pos - 1]]:
                order[pos] = order[pos - 1]
                pos -= 1
            order[pos] = j
        return order^
    var tmp = List[Int](length=n, fill=0)
    for p in range(bit_width_of[bits]() // 8):
        if (changed >> Scalar[bits](8 * p)) & 255:
            _radix_pass(keys, order, Span(tmp), p)
            swap(order, tmp)
    return order^


def float_sort[
    dtype: DType, //, *, width: Int = simd_width_of[Scalar[dtype]]()
](values: MutSpan[Scalar[dtype], _]):
    """Stably sort Float32 or Float64 values in place, ascending.

    Negative infinity precedes finite keys and positive infinity
    follows them. Signed zeros tie. All NaNs tie and sort last.
    Retain every original bit pattern. Empty and singletons do
    nothing. No retained borrows. Positions may change. Width is
    1, 2, 4, 8 or 16. O(1+n) time and O(n+256) scratch.
    """
    if len(values) < 2:
        return
    var order = _order[width](values)
    if order:
        _apply_sources(values, order)


def float_sort[
    T: Movable, dtype: DType, //, *, width: Int = simd_width_of[Scalar[dtype]]()
](values: MutSpan[T, _], key: Some[def(T) -> Scalar[dtype]]):
    """As float_sort for records with nonraising floating projections.

    If n>=2, call key once per record in input order before moving
    records. Otherwise do nothing. No copies or escaping borrows.
    O(1+n) work plus key and move costs. O(n+256) scratch.
    """
    if len(values) < 2:
        return
    var keys = List[Scalar[dtype]](capacity=len(values))
    for i in range(len(values)):
        keys.append(key(values[i]))
    var order = _order[width](keys)
    if order:
        _apply_sources(values, order)
