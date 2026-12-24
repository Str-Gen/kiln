"""Ordered streaming algorithms on borrowed spans."""

from std.collections import ImmSpan, MutSpan
from std.bit import log2_floor, count_trailing_zeros
from std.memory import bitcast, pack_bits
from .monoid import IntSum, Monoid
from ._lane_mask import _lane_mask


union StreamError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid streaming inputs, detected before the first output."""

    case length_mismatch()
    case invalid_start()


def _segmented_sum[
    width: Int
](values: ImmSpan[Int, _], flags: ImmSpan[UInt8, _], initial: Int) -> List[Int]:
    """Full equal-length blocks then tail. Unseeded subgroups may wrap."""
    var end = len(values) - len(values) % width
    var seed = SIMD[.uint, width](bitcast[.uint](initial))
    var carry = seed
    var zero = SIMD[.uint, width](0)
    # SAFETY: Each output index receives one initialized Int below before
    # the list can be read. All input lengths were checked by the caller.
    var result = List[Int](unsafe_uninit_length=len(values))
    var dst = result.unsafe_ptr()
    var src = values.unsafe_ptr()
    var masks = flags.unsafe_ptr()
    for i in range(0, end, width):
        # SAFETY: Both spans have at least width lanes at i. Require
        # only scalar alignment, including on a misaligned subspan.
        var block = bitcast[.uint](src.unsafe_load[width=width](i))
        var starts = masks.unsafe_load[width=width](i)
        if starts.reduce_or() == 0:
            comptime for stage in range(log2_floor(width)):
                block += block.shift_right[1 << stage]()
            block += carry
        elif starts.ne(0).reduce_and():
            block += seed
        else:
            comptime for stage in range(log2_floor(width)):
                var preceding = block.shift_right[1 << stage]()
                block += starts.eq(0).select(preceding, zero)
                starts |= starts.shift_right[1 << stage]()
            block += starts.eq(0).select(carry, seed)
        carry = SIMD[.uint, width](block[width - 1])
        # SAFETY: Full distinct output block in bounds as above.
        dst.unsafe_store[width=width](i, bitcast[.int](block))
    var acc = carry[0]
    for i in range(end, len(values)):
        if flags[i] != 0:
            acc = seed[0]
        acc += bitcast[.uint](values[i])
        # SAFETY: i indexes a distinct remaining output slot.
        dst.unsafe_store(i, bitcast[.int](acc))
    return result^


def segmented_inclusive_scan[
    M: Monoid, width: Int = 1
](
    values: ImmSpan[M.Value, _],
    flags: ImmSpan[UInt8, _],
    initial: M.Value = M.identity(),
) raises StreamError -> List[M.Value]:
    """Own seeded left folds. Restart before each nonzero flag and at zero.

    Require equal lengths (else length_mismatch), associative combine
    and representable seeded prefixes. Empty spans produce an empty list.
    No mutation or escaping borrows. O(n+1) time and output, O(1)
    scratch for constant-cost elements and operations and fixed width.
    Any positive power of two width is valid. Only IntSum uses SIMD.
    """
    if len(values) != len(flags):
        raise StreamError.length_mismatch()
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if M == IntSum and width > 1:
        var ints = rebind[ImmSpan[Int, values.origin]](values)
        return rebind_var[List[M.Value]](
            _segmented_sum[width](ints, flags, rebind[Int](initial))
        )
    var result = List[M.Value](capacity=len(values))
    var acc = initial.copy()
    for i in range(len(values)):
        if flags[i] != 0:
            acc = initial.copy()
        acc = M.combine(acc, values[i])
        result.append(acc.copy())
    return result^


def transform_reduce[
    A: AnyType, B: AnyType, T: Movable & Deinitable, U: Movable & Deinitable
](
    left: ImmSpan[A, _],
    right: ImmSpan[B, _],
    var initial: T,
    transform: Some[def(A, B) -> U],
    combine: Some[def(T, U) -> T],
) raises StreamError -> T:
    """Fold pairs left to right with one transform then one combine per pair.

    Consume initial, returning it unchanged on empty spans. Equal lengths
    required. On mismatch raise length_mismatch before either callback.
    No mutation of the spans or implicit copy of their elements. Callers
    supply valid operations and own any callback effects. O(n+1) time
    and O(1) scratch for constant-cost elements and operations.
    """
    if len(left) != len(right):
        raise StreamError.length_mismatch()
    for i in range(len(left)):
        var term = transform(left[i], right[i])
        initial = combine(initial, term)
    return initial^


def dot_product[
    width: Int = 1
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], initial: Float64 = 0
) raises StreamError -> Float64:
    """Sum pairwise products. The default width folds in input order.

    Require equal lengths (else length_mismatch) and a positive power
    of two width. For width>1, accumulate complete blocks in zeroed
    lanes, then add lanes in order to initial, then add tail products.
    With no complete block, fold directly into initial. This can change
    floating-point results. Use --fp-mode contract=off for separate
    multiplication and addition. No checks for nonfinite values.
    Empty returns initial. O(n+1) time at fixed width and O(width)
    scratch, no input mutation or escaping borrows.
    """
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if width > 1:
        if len(a) != len(b):
            raise StreamError.length_mismatch()
        var end = len(a) - len(a) % width
        var total = initial
        if end:
            var partial = SIMD[.float64, width](0)
            var x = a.unsafe_ptr()
            var y = b.unsafe_ptr()
            for i in range(0, end, width):
                # SAFETY: Each equal-length input has width elements
                # at i. Both loads require only scalar alignment.
                partial += x.unsafe_load[width=width](i) * y.unsafe_load[
                    width=width
                ](i)
            comptime for lane in range(width):
                total += partial[lane]
        for i in range(end, len(a)):
            total += a[i] * b[i]
        return total

    def product(x: Float64, y: Float64) -> Float64:
        return x * y

    def add(x: Float64, y: Float64) -> Float64:
        return x + y

    return transform_reduce(a, b, initial, product, add)


def compact_masked[
    T: Copyable & Deinitable, //, width: Int = 1
](
    values: ImmSpan[T, _],
    flags: ImmSpan[UInt8, _],
    output: MutSpan[T, _],
    start: Int = 0,
) raises StreamError -> Tuple[Int, Int]:
    """Copy selected elements into initialized output. Return (next, written).

    From start through the end, copy one value per nonzero flag in order.
    next is the first selected index that did not fit or len(values).
    Even an empty output skips unselected input. Empty input returns (0,0).
    Check lengths then 0<=start<=len(values) before writing. Require
    disjoint output storage. Preserve the unwritten suffix. No resizing
    or escaping references. Mask width 1 (scalar), 8, 16, 32 or 64.
    O(1+len(values)-start) worst-case work and
    O(1) scratch with constant-cost value copies and destruction.
    """
    if len(values) != len(flags):
        raise StreamError.length_mismatch()
    if start < 0 or start > len(values):
        raise StreamError.invalid_start()
    comptime assert width == 1 or (
        8 <= width and width <= 64 and (width & (width - 1)) == 0
    ), "compact_masked width must be 1, 8, 16, 32 or 64"
    var written = 0
    var cursor = start
    comptime if width > 1:
        while len(values) - cursor >= width:
            # SAFETY: Complete block of byte flags at cursor, with
            # equal input lengths checked above. No extra alignment.
            var mask = flags.unsafe_ptr().unsafe_load[width=width](cursor).ne(0)
            if mask.reduce_and() and len(output) - written >= width:
                for j in range(width):
                    output[written + j] = values[cursor + j].copy()
                written += width
            else:
                var bits = UInt64(pack_bits(mask))
                while bits != 0:
                    var index = cursor + Int(count_trailing_zeros(bits))
                    if written == len(output):
                        return (index, written)
                    output[written] = values[index].copy()
                    written += 1
                    bits &= bits - 1
            cursor += width
    for i in range(cursor, len(values)):
        if flags[i] != 0:
            if written == len(output):
                return (i, written)
            output[written] = values[i].copy()
            written += 1
    return (len(values), written)


struct ByteSet(Copyable, Movable, Sized):
    """Fixed membership table for a reusable set of bytes. O(1) copy and move.
    """

    var _table: SIMD[.uint8, 32]
    var _size: Int

    def __init__(out self, needles: ImmSpan[UInt8, _]):
        """Build from any m bytes in O(m+1) time and O(1) space.

        Duplicates have no effect. Empty input builds the empty set.
        No mutation, allocation or retained reference.
        """
        self._table = SIMD[.uint8, 32](0)
        self._size = 0
        for b in needles:
            var i = Int(b & 31)
            var bit = UInt8(1) << (b >> 5)
            if (self._table[i] & bit) == 0:
                self._table[i] |= bit
                self._size += 1

    def __len__(self) -> Int:
        """Return the number of distinct bytes, from 0 to 256, in O(1)."""
        return self._size

    def __contains__(self, value: UInt8) -> Bool:
        """Test one byte without mutation in O(1)."""
        return (self._table[Int(value & 31)] & (UInt8(1) << (value >> 5))) != 0

    @inline(.always)
    def matches[
        width: Int
    ](self, block: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        """Test all byte lanes independently without mutation or allocation.

        Use width 1, 8, 16, 32 or 64. Constant work at fixed width.
        An empty set gives an all-false mask.
        """
        comptime assert width in (1, 8, 16, 32, 64), "invalid byte set width"
        comptime if width == 1:
            return SIMD[.bool, width](fill=block[0] in self)
        else:
            var lower = self._table.slice[16, offset=0]()
            var upper = self._table.slice[16, offset=16]()
            var one_hot = SIMD[.uint8, 16](
                1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128
            )
            # Both table indices fit four bits and the bit index
            # fits three. All dynamic shuffles stay inside 16 lanes.
            var indices = block & 15
            var entries = (
                (block & 16)
                .eq(0)
                .select(
                    lower._dynamic_shuffle(indices),
                    upper._dynamic_shuffle(indices),
                )
            )
            var bits = one_hot._dynamic_shuffle(block >> 5)
            return (entries & bits).ne(0)

    def find_first[
        width: Int = 1
    ](
        self, data: ImmSpan[UInt8, _], start: Int = 0
    ) raises StreamError -> Optional[Int]:
        """Return the first member's byte index from start, or None.

        Require 0<=start<=len(data), else raise invalid_start.
        Empty set or suffix never matches. No mutation or retained
        borrow. Width 1 (scalar), 8, 16, 32 or 64.
        O(1+len(data)-start) worst-case time, O(1) scratch.
        """
        comptime assert width == 1 or (
            8 <= width and width <= 64 and (width & (width - 1)) == 0
        ), "find_first width must be 1, 8, 16, 32 or 64"
        if start < 0 or start > len(data):
            raise StreamError.invalid_start()
        if self._size == 0:
            return None
        var cursor = start
        comptime if width > 1:
            while len(data) - cursor >= width:
                # SAFETY: All lanes exist inside the input span.
                var block = data.unsafe_ptr().unsafe_load[width=width](cursor)
                var hits = _lane_mask(self.matches[width](block))
                if hits != 0:
                    return cursor + Int(count_trailing_zeros(hits))
                cursor += width
        for i in range(cursor, len(data)):
            if data[i] in self:
                return i
        return None
