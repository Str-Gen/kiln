"""Runtime-sized dense bitsets with scalar and SIMD bulk kernels. See docs/dynamic-bitset.md."""

from std.bit import bit_reverse, pop_count, count_trailing_zeros
from std.collections import ImmSpan, MutSpan, Span
from std.sys import simd_width_of


enum BitOrder(Equatable, ImplicitlyCopyable, Writable):
    """Position of the first logical bit in each numeric UInt64 block."""

    case lsb_first
    case msb_first

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


def _ordered_blocks(words: List[UInt64], order: BitOrder) -> List[UInt64]:
    # Bit reversal is its own inverse. Never inherit spare input capacity.
    var result = List[UInt64](capacity=len(words))
    if order == BitOrder.lsb_first:
        result.extend(Span(words))
    else:
        for word in words:
            result.append(bit_reverse(word))
    return result^


@fieldwise_init
struct _WordOperation(ImplicitlyCopyable):
    comptime AND = Self(0)
    comptime OR = Self(1)
    comptime XOR = Self(2)

    var _kind: Int

    @staticmethod
    def apply[
        op: Self, width: Int
    ](a: SIMD[DType.uint64, width], b: SIMD[DType.uint64, width]) -> type_of(a):
        comptime match op._kind:
            case 0:
                return a & b
            case 1:
                return a | b
            case 2:
                return a ^ b
            case _:
                comptime assert False, "invalid word operation"


def _combine_words[
    operation: _WordOperation, width: Int
](
    lhs: ImmSpan[UInt64, _],
    rhs: ImmSpan[UInt64, _],
    destination: MutSpan[UInt64, _],
):
    """Equal-length spans; destination must not overlap either input.

    Inputs may alias each other. Only 8-byte alignment is required. Each full
    vector is in bounds; remaining words use scalar loads/stores.
    """
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if width > 1:
        if len(lhs) < 2 * width:
            _combine_words[operation, 1](lhs, rhs, destination)
            return
    var end = len(lhs) - len(lhs) % width
    var a = lhs.unsafe_ptr()
    var b = rhs.unsafe_ptr()
    var dst = destination.unsafe_ptr()
    for i in range(0, end, width):
        var av = a.unsafe_load[width=width, alignment=8](i)
        var bv = b.unsafe_load[width=width, alignment=8](i)
        var result = _WordOperation.apply[operation](av, bv)
        dst.unsafe_store[width=width, alignment=8](i, result)
    for i in range(end, len(lhs)):
        destination[i] = _WordOperation.apply[operation, 1](lhs[i], rhs[i])


def _count_words[
    width: Int, intersection: Bool
](lhs: ImmSpan[UInt64, _], rhs: ImmSpan[UInt64, _]) -> Int:
    """Count words (or pairwise AND); equal lengths, total fits Int.

    Read-only spans may alias and need only 8-byte alignment. No allocation.
    """
    comptime assert width > 0 and (width & (width - 1)) == 0
    comptime if width > 1:
        if len(lhs) < 2 * width:
            return _count_words[1, intersection](lhs, rhs)
    var end = len(lhs) - len(lhs) % width
    var a = lhs.unsafe_ptr()
    var b = rhs.unsafe_ptr()
    var totals = SIMD[DType.uint64, width](0)
    for i in range(0, end, width):
        var word = a.unsafe_load[width=width, alignment=8](i)
        comptime if intersection:
            word &= b.unsafe_load[width=width, alignment=8](i)
        totals += pop_count(word)
    var total = Int(totals.reduce_add())
    for i in range(end, len(lhs)):
        var word = lhs[i]
        comptime if intersection:
            word &= rhs[i]
        total += Int(pop_count(word))
    return total


@always_inline
def _pack_blocks[
    width: Int, reverse: Bool, shifted: Bool
](src: ImmSpan[UInt64, _], i: Int, r: Int) -> SIMD[DType.uint64, width]:
    # SAFETY: the caller bounds each group by the output length,
    # one shorter than src for the shifted load at i + 1.
    var ptr = src.unsafe_ptr()
    var lo = ptr.unsafe_load[width=width, alignment=8](i)
    comptime if reverse:
        lo = bit_reverse(lo)
    comptime if shifted:
        var hi = ptr.unsafe_load[width=width, alignment=8](i + 1)
        comptime if reverse:
            hi = bit_reverse(hi)
        return (lo >> UInt64(64 - r)) | (hi << UInt64(r))
    else:
        return lo


def _write_blocks[
    width: Int, reverse: Bool, shifted: Bool
](src: ImmSpan[UInt64, _], dst: MutSpan[UInt64, _], r: Int):
    var end = len(dst) - len(dst) % width
    var ptr = dst.unsafe_ptr()
    var start = 0
    comptime if shifted and width == 8 and simd_width_of[UInt64]() == 4:
        # Schedule pairs of groups together on 256-bit targets. Both
        # shifted loads fit because src has one extra word.
        start = end - end % (2 * width)
        for i in range(0, start, 2 * width):
            var pair = _pack_blocks[2 * width, reverse, True](src, i, r)
            ptr.unsafe_store[width=2 * width, alignment=8](i, pair)
    for i in range(start, end, width):
        var word = _pack_blocks[width, reverse, shifted](src, i, r)
        ptr.unsafe_store[width=width, alignment=8](i, word)
    for i in range(end, len(dst)):
        dst[i] = _pack_blocks[1, reverse, shifted](src, i, r)


struct DynamicBitSet(Copyable, Movable, Sized):
    """Own ceil(n/64) words with zero padding above n.

    Copies are independent, O(k) time/space. No references or iterators escape;
    mutations invalidate no public handles. Bounds below are worst-case, with
    constant-time machine-word operations; empty operations take O(1).
    """

    var _words: List[UInt64]
    var _size: Int

    def __init__(out self, size: Int = 0, value: Bool = False) raises:
        """Create size identical bits in O(k) time/space; reject size < 0."""
        if size < 0:
            raise Error("bitset size must be nonnegative")
        self._size = size
        self._words = List[UInt64]()
        var k = size // 64 + Int(size % 64 != 0)
        self._words.reserve(k)
        var word = UInt64(0)
        if value:
            word = ~word
        for _ in range(k):
            self._words.append(word)
        self._mask_tail()

    def __len__(self) -> Int:
        """Return the bit universe size (not cardinality), O(1)."""
        return self._size

    @staticmethod
    def from_blocks(
        size: Int, blocks: List[UInt64], order: BitOrder
    ) raises -> Self:
        """Copy exactly ceil(size/64) increasing blocks with zero padding.

        Reject negative size, wrong count or nonzero padding. Empty uses
        no blocks. O(1+words) time and space. See docs/blue1/bit_blocks.md.
        """
        if size < 0:
            raise Error("negative bit count")
        var tail = size % 64
        if len(blocks) != size // 64 + Int(tail != 0):
            raise Error("incorrect block count")
        if tail:
            var last = blocks[len(blocks) - 1]
            if order == BitOrder.msb_first:
                last = bit_reverse(last)
            if last >> UInt64(tail):
                raise Error("nonzero padding")
        var result = Self()
        result._words = _ordered_blocks(blocks, order)
        result._size = size
        return result^

    def assign_blocks(
        mut self, size: Int, blocks: List[UInt64], order: BitOrder
    ) raises:
        """Replace from borrowed blocks. Same rules and costs as from_blocks.

        Invalid inputs leave this bitset unchanged. Old copies stay valid.
        """
        self = Self.from_blocks(size, blocks, order)

    def to_blocks(self, order: BitOrder) -> List[UInt64]:
        """Return independent words in O(1+words) time and space, [] if empty.

        The first bit of each block is bit 0 for lsb_first or 63 for
        msb_first. Unused bits in the last block are zero in that order.
        """
        return _ordered_blocks(self._words, order)

    def _mask_tail(mut self):
        var tail = self._size % 64
        if tail != 0:
            self._words[len(self._words) - 1] &= (UInt64(1) << UInt64(tail)) - 1

    def _check_index(self, index: Int) raises:
        if index < 0 or index >= self._size:
            raise Error("bit index out of range")

    def test(self, index: Int) raises -> Bool:
        """Read a bit, O(1); raise unless 0 <= index < len(self)."""
        self._check_index(index)
        return (
            self._words[index // 64] & (UInt64(1) << UInt64((index % 64)))
        ) != 0

    def set(mut self, index: Int, value: Bool = True) raises:
        """Assign a bit, O(1); invalid indices raise before mutation."""
        self._check_index(index)
        var mask = UInt64(1) << UInt64((index % 64))
        if value:
            self._words[index // 64] |= mask
        else:
            self._words[index // 64] &= ~mask

    def reset(mut self, index: Int) raises:
        """Clear a bit, O(1); invalid indices raise before mutation."""
        self.set(index, False)

    def flip(mut self, index: Int) raises:
        """Toggle a bit, O(1); invalid indices raise before mutation."""
        self._check_index(index)
        self._words[index // 64] ^= UInt64(1) << UInt64((index % 64))

    def set_range[
        width: Int = 1
    ](mut self, lo: Int, hi: Int, value: Bool = True) raises:
        """Assign [lo,hi) in O(1+touched words) time and O(1) space.

        Require 0 <= lo <= hi <= len(self). Invalid bounds raise unchanged.
        Empty is a no-op. Choose a positive power-of-two word width,
        default 1 (scalar). See docs/blue1/bit_ranges.md.
        """
        if value:
            self._edit_range[_WordOperation.OR, width](lo, hi)
        else:
            self.reset_range[width](lo, hi)

    def reset_range[width: Int = 1](mut self, lo: Int, hi: Int) raises:
        """Clear [lo,hi) in place. Same bounds and costs as set_range."""
        self._edit_range[_WordOperation.AND, width](lo, hi)

    def flip_range[width: Int = 1](mut self, lo: Int, hi: Int) raises:
        """Toggle [lo,hi) in place. Same bounds and costs as set_range."""
        self._edit_range[_WordOperation.XOR, width](lo, hi)

    def _masked[op: _WordOperation](mut self, i: Int, var mask: UInt64):
        comptime if op._kind == _WordOperation.AND._kind:
            mask = ~mask
        self._words[i] = _WordOperation.apply[op, 1](self._words[i], mask)

    def _edit_range[
        op: _WordOperation, width: Int
    ](mut self, lo: Int, hi: Int) raises:
        if lo < 0 or hi < lo or hi > self._size:
            raise Error("invalid bit range")
        if lo == hi:
            return
        var first = lo // 64
        var last = (hi - 1) // 64
        var left = ~UInt64(0) << UInt64(lo % 64)
        var right = ~UInt64(0) >> UInt64(63 - (hi - 1) % 64)
        if first == last:
            self._masked[op](first, left & right)
            return
        self._masked[op](first, left)
        comptime assert width > 0 and (width & (width - 1)) == 0
        var start = first + 1
        comptime if width > 1:
            var end = last - (last - start) % width
            # Only complete vectors strictly between the two edge words.
            # The List owns aligned UInt64 storage and cannot resize here.
            var ptr = self._words.unsafe_ptr()
            for i in range(start, end, width):
                var out_word = SIMD[DType.uint64, width](0)
                comptime if op._kind == _WordOperation.OR._kind:
                    out_word = ~out_word
                elif op._kind == _WordOperation.XOR._kind:
                    out_word = ~ptr.unsafe_load[width=width, alignment=8](i)
                ptr.unsafe_store[width=width, alignment=8](i, out_word)
            start = end
        for i in range(start, last):
            self._masked[op](i, ~UInt64(0))
        self._masked[op](last, right)

    def set_all(mut self):
        """Set all logical bits, O(k), preserving size; empty is a no-op."""
        for i in range(len(self._words)):
            self._words[i] = ~UInt64(0)
        self._mask_tail()

    def reset_all(mut self):
        """Clear all bits, O(k), preserving size; empty is a no-op."""
        for i in range(len(self._words)):
            self._words[i] = 0

    def flip_all(mut self):
        """Complement in place, O(k); empty is a no-op; padding stays zero."""
        for i in range(len(self._words)):
            self._words[i] = ~self._words[i]
        self._mask_tail()

    def __invert__(self) -> Self:
        """Return an independent complement, O(k) time/space; empty stays empty.
        """
        var result = self.copy()
        result.flip_all()
        return result^

    def count[width: Int = 1](self) -> Int:
        """Cardinality, O(k) time/O(width) scratch; empty returns zero.

        Width is a positive power of two; width=1 retains the scalar baseline.
        The default is scalar. Does not mutate or allocate.
        """
        return _count_words[width, False](Span(self._words), Span(self._words))

    def intersection_count[width: Int = 1](self, other: Self) raises -> Int:
        """Count common bits without allocation, O(k) time/O(width) scratch.

        Require equal sizes; inputs may alias and are unchanged. Empty returns
        zero. Width is a positive power of two; width=1 is the scalar baseline.
        """
        self._check_size(other)
        return _count_words[width, True](Span(self._words), Span(other._words))

    def intersects[width: Int = 1](self, other: Self) -> Bool:
        """Test for a shared one. Empty gives False. Lengths may differ.

        Read-only, including aliases. O(1+min(k1,k2)) worst-case work,
        O(width) scratch. Power-of-two width through 64, scalar default.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid block width"
        var n = min(len(self._words), len(other._words))
        var end = n - n % width
        var a = self._words.unsafe_ptr()
        var b = other._words.unsafe_ptr()
        # SAFETY: both word arrays cover [0, end). Zero padding in
        # the shorter operand excludes any bits outside its length.
        for i in range(0, end, width):
            var x = a.unsafe_load[width=width, alignment=8](i)
            var y = b.unsafe_load[width=width, alignment=8](i)
            if (x & y).reduce_or() != 0:
                return True
        for i in range(end, n):
            if self._words[i] & other._words[i]:
                return True
        return False

    def any(self) -> Bool:
        """Return whether a bit is set, O(k); empty returns False."""
        for i in range(len(self._words)):
            if self._words[i] != 0:
                return True
        return False

    def all(self) -> Bool:
        """Return whether every logical bit is set, O(k); empty returns True."""
        return self.count() == self._size

    def _check_size(self, other: Self) raises:
        if self._size != other._size:
            raise Error("bitset sizes must match")

    def bit_and[width: Int = 1](self, other: Self) raises -> Self:
        """Independent AND, O(k) time/space; require equal sizes.

        Inputs may alias; neither is mutated. Empty produces an empty result.
        Width is a positive power of two; width=1 retains the scalar baseline.
        No public handles are invalidated. Scratch uses O(width) words.
        """
        self._check_size(other)
        var result = self.copy()
        _combine_words[_WordOperation.AND, width](
            Span(self._words), Span(other._words), Span(result._words)
        )
        return result^

    def __and__(self, other: Self) raises -> Self:
        """Independent AND at scalar width; see bit_and."""
        return self.bit_and(other)

    def bit_or[width: Int = 1](self, other: Self) raises -> Self:
        """Independent OR, O(k) time/space; require equal sizes.

        Inputs may alias; neither is mutated. Empty produces an empty result.
        Width is a positive power of two; width=1 retains the scalar baseline.
        No public handles are invalidated. Scratch uses O(width) words.
        """
        self._check_size(other)
        var result = self.copy()
        _combine_words[_WordOperation.OR, width](
            Span(self._words), Span(other._words), Span(result._words)
        )
        return result^

    def __or__(self, other: Self) raises -> Self:
        """Independent OR at scalar width; see bit_or."""
        return self.bit_or(other)

    def bit_xor[width: Int = 1](self, other: Self) raises -> Self:
        """Independent XOR, O(k) time/space; require equal sizes.

        Inputs may alias; neither is mutated. Empty produces an empty result.
        Width is a positive power of two; width=1 retains the scalar baseline.
        No public handles are invalidated. Scratch uses O(width) words.
        """
        self._check_size(other)
        var result = self.copy()
        _combine_words[_WordOperation.XOR, width](
            Span(self._words), Span(other._words), Span(result._words)
        )
        return result^

    def __xor__(self, other: Self) raises -> Self:
        """Independent XOR at scalar width; see bit_xor."""
        return self.bit_xor(other)

    def push_back(mut self, value: Bool) raises:
        """Append one bit, including to an empty set. Preserve the prefix.

        Reject size overflow before mutation. Amortized O(1) from empty,
        worst-case O(1+k) work and peak words on reallocation.
        """
        if self._size == Int.max:
            raise Error("bitset size overflow")
        var shift = self._size % 64
        if not shift:
            self._words.append(UInt64(value))
        elif value:
            # The first unused bit and all later padding are zero.
            self._words[self._size // 64] |= UInt64(1) << UInt64(shift)
        self._size += 1

    def pop_back(mut self) raises -> Bool:
        """Remove and return the final bit. Raise on empty without mutation.

        O(1) time and scratch. Preserve earlier values and retain capacity.
        """
        if self._size == 0:
            raise Error("cannot pop an empty bitset")
        self._size -= 1
        var shift = self._size % 64
        if not shift:
            # The only logical bit is bit zero. All padding was clear.
            return Bool(self._words.pop())
        var mask = UInt64(1) << UInt64(shift)
        ref last = self._words[self._size // 64]
        var result = Bool(last & mask)
        last &= ~mask
        return result

    def append_blocks[
        width: Int = 1
    ](
        mut self,
        blocks: ImmSpan[UInt64, _],
        order: BitOrder = BitOrder.lsb_first,
    ) raises:
        """Append all 64 bits of each borrowed block. Empty is a no-op.

        Reject size overflow before mutation. Preserve old indices.
        O(1+m) amortized work for m words from empty, O(1+k+m) peak
        words and work when growing. Power-of-two width through 64.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid block width"
        var n = len(blocks)
        if not n:
            return
        if n > (Int.max - self._size) // 64:
            raise Error("bitset size overflow")
        var old = len(self._words)
        # SAFETY: _fill_blocks initializes exactly n new UInt64s. No
        # operation can raise or reallocate during the fill.
        self._words.resize(unsafe_uninit_length=old + n)
        var r = self._size % 64
        if order == BitOrder.lsb_first:
            self._fill_blocks[width, False](blocks, old, r)
        else:
            self._fill_blocks[width, True](blocks, old, r)
        self._size += 64 * n

    def _fill_blocks[
        width: Int, reverse: Bool
    ](mut self, src: ImmSpan[UInt64, _], old: Int, r: Int):
        var n = len(src)
        if not r:
            _write_blocks[width, reverse, False](
                src, MutSpan(self._words)[old:], 0
            )
            return
        var first = src[0]
        var last = src[n - 1]
        comptime if reverse:
            first = bit_reverse(first)
            last = bit_reverse(last)
        self._words[old - 1] |= first << UInt64(r)
        _write_blocks[width, reverse, True](
            src, MutSpan(self._words)[old : old + n - 1], r
        )
        self._words[old + n - 1] = last >> UInt64(64 - r)

    def resize(mut self, size: Int, value: Bool = False) raises:
        """Preserve the common prefix and fill new bits with value.

        Reject negative size before mutation. Work in place: amortized
        O(1 + words added or removed), worst O(1+max(old,new) words) on
        reallocation. Growth at least doubles a full buffer. Shrinking to
        a quarter of the capacity or less reallocates to the exact size, so
        no more than four times the live words stay reserved. Resizing to
        zero releases all backing words.
        """
        if size < 0:
            raise Error("bitset size must be nonnegative")
        var words = size // 64 + Int(size % 64 != 0)
        var old = len(self._words)
        if size > self._size:
            var fill = ~UInt64(0) if value else UInt64(0)
            if self._size % 64:
                # All padding is zero, so only a fill of ones writes here.
                self._words[old - 1] |= fill << UInt64(self._size % 64)
            if words > self._words.capacity():
                self._words.reserve(max(words, 2 * self._words.capacity()))
            self._words.resize(words, fill)
        elif words <= self._words.capacity() // 4:
            var kept = List[UInt64](capacity=words)
            kept.extend(Span(self._words)[:words])
            self._words = kept^
        else:
            self._words.shrink(words)
        self._size = size
        self._mask_tail()

    def shift_left(mut self, amount: Int) raises:
        """Move bits toward higher indices, zero fill, O(k), O(1) extra space.

        Size is unchanged. Reject negative amounts before mutation; amounts
        >= size clear all bits. Zero and empty shifts are no-ops.
        """
        if amount < 0:
            raise Error("shift must be nonnegative")
        if amount >= self._size:
            self.reset_all()
            return
        var whole = amount // 64
        var part = amount % 64
        for i in range(len(self._words) - 1, -1, -1):
            var word = UInt64(0)
            if i >= whole:
                word = self._words[i - whole] << UInt64(part)
                if part != 0 and i > whole:
                    word |= self._words[i - whole - 1] >> UInt64((64 - part))
            self._words[i] = word
        self._mask_tail()

    def shift_right(mut self, amount: Int) raises:
        """Move bits toward lower indices, zero fill, O(k), O(1) extra space.

        Size is unchanged. Reject negative amounts before mutation; amounts
        >= size clear all bits. Zero and empty shifts are no-ops.
        """
        if amount < 0:
            raise Error("shift must be nonnegative")
        if amount >= self._size:
            self.reset_all()
            return
        var whole = amount // 64
        var part = amount % 64
        for i in range(len(self._words)):
            var word = UInt64(0)
            if i + whole < len(self._words):
                word = self._words[i + whole] >> UInt64(part)
                if part != 0 and i + whole + 1 < len(self._words):
                    word |= self._words[i + whole + 1] << UInt64((64 - part))
            self._words[i] = word

    def __lshift__(self, amount: Int) raises -> Self:
        """Return an independent left shift, O(k) time/space; see shift_left."""
        var result = self.copy()
        result.shift_left(amount)
        return result^

    def __rshift__(self, amount: Int) raises -> Self:
        """Return an independent right shift, O(k) time/space; see shift_right.
        """
        var result = self.copy()
        result.shift_right(amount)
        return result^

    def _find_from(self, start: Int) -> Int:
        if start >= self._size:
            return self._size
        var i = start // 64
        var word = self._words[i] & (~UInt64(0) << UInt64(start % 64))
        while True:
            if word:
                return min(self._size, 64 * i + Int(count_trailing_zeros(word)))
            i += 1
            if i == len(self._words):
                return self._size
            word = self._words[i]

    def find_first(self) -> Int:
        """Lowest set bit or len(self). Read only, O(1 + scanned words)."""
        return self._find_from(0)

    def find_next(self, index: Int) raises -> Int:
        """Next set bit strictly after index, or len(self) at/past end.

        Negative index raises. Read only, O(1 + scanned words), O(1) space.
        """
        if index < 0:
            raise Error("negative bit position")
        if index >= self._size:
            return self._size
        return self._find_from(index + 1)

    def set_bits(self) -> List[Int]:
        """Owned ascending indices, [] if none. O(words + hits + 1) time.

        O(hits + 1) storage. No mutation. All writers clear tail padding.
        """
        var result = List[Int]()
        for i in range(len(self._words)):
            var word = self._words[i]
            while word:
                result.append(64 * i + Int(count_trailing_zeros(word)))
                word &= word - 1
        return result^
