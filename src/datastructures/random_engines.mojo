"""Local reproducible integer random engines."""

from std.collections import MutSpan
from .integer_factors import _gcd_unsigned
from .integer_bounds import bit_field_mask

comptime _Wide = SIMD[DType.uint128, 1]


trait RandomWordEngine:
    """Mutable, reproducible source of bounded unsigned words.

    Return each word in the inclusive compile-time interval [min_word,max_word].
    Engines used for sampling must provide the intended uniform word behavior.
    Caller owns state and chooses seeds; no global or cryptographic state.
    """

    comptime min_word: UInt64
    comptime max_word: UInt64

    def next_word(mut self) -> UInt64:
        ...


struct LinearCongruentialEngine[
    multiplier: UInt64, increment: UInt64, modulus: UInt64
](ImplicitlyCopyable, RandomWordEngine):
    """Affine recurrence x'=(a*x+c) mod m with independently copied state.

    A zero modulus denotes 2^64 wrapping. For nonzero m require m>1 and
    coefficients below m. A purely multiplicative engine requires a
    multiplier coprime to its modulus to keep the advertised nonzero range.
    Noncryptographic; statistical properties depend on parameter selection.
    """

    comptime min_word = UInt64(1) if Self.increment == 0 else UInt64(0)
    comptime max_word = UInt64.max if Self.modulus == 0 else Self.modulus - 1
    var _state: UInt64

    def __init__(out self, seed: UInt64 = 1):
        """Initialize in O(1); seed is reduced and multiplicative zero maps to one.
        """
        comptime assert Self.modulus != 1
        comptime assert Self.modulus == 0 or (
            Self.multiplier < Self.modulus and Self.increment < Self.modulus
        )
        comptime if Self.increment == 0:
            comptime if Self.modulus == 0:
                comptime assert Self.multiplier & 1 == 1
            else:
                comptime assert (
                    _gcd_unsigned(Self.multiplier, Self.modulus) == 1
                )
        self._state = 0
        self.seed(seed)

    def seed(mut self, value: UInt64 = 1):
        """Reset the stream in O(1) time and space."""
        comptime if Self.modulus == 0:
            self._state = value
        else:
            self._state = value % Self.modulus
        comptime if Self.increment == 0:
            if self._state == 0:
                self._state = 1

    def state(self) -> UInt64:
        """Return the current state in O(1)."""
        return self._state

    @staticmethod
    def _affine(a: UInt64, x: UInt64, c: UInt64) -> UInt64:
        comptime if Self.modulus == 0:
            return a * x + c
        else:
            return UInt64(
                (_Wide(a) * _Wide(x) + _Wide(c)) % _Wide(Self.modulus)
            )

    def next_word(mut self) -> UInt64:
        """Advance and return the new state in O(1) word operations."""
        self._state = Self._affine(Self.multiplier, self._state, Self.increment)
        return self._state

    def discard(mut self, var count: UInt64):
        """Advance count steps by affine composition in O(log(count+1)) work.

        Zero is a no-op; O(1) scratch. No outputs or external effects.
        """
        var a = Self.multiplier
        var c = Self.increment
        var acc_a = UInt64(1)
        var acc_c = UInt64(0)
        while count != 0:
            if count & 1:
                acc_c = Self._affine(a, acc_c, c)
                acc_a = Self._affine(a, acc_a, 0)
            c = Self._affine(a, c, c)
            a = Self._affine(a, a, 0)
            count >>= 1
        self._state = Self._affine(acc_a, self._state, acc_c)


struct MT19937(Copyable, Movable, RandomWordEngine):
    """32-bit MT19937 stream, local 624-word state and independent copies.

    Scalar seeding follows the standard 32-bit recurrence. This engine is
    intended for reproducible simulation, not cryptographic security.
    """

    comptime min_word = UInt64(0)
    comptime max_word = UInt64(UInt32.max)
    var _state: Array[UInt32, 624]
    var _index: Int

    def __init__(out self, seed: UInt32 = 5489):
        """Seed in O(624) word operations with fixed state storage."""
        self._state = Array[UInt32, 624](fill=0)
        self._index = 624
        self.seed(seed)

    def seed(mut self, value: UInt32 = 5489):
        """Reset to the deterministic scalar-seeded stream."""
        self._state[0] = value
        for i in range(1, 624):
            var last = self._state[i - 1]
            self._state[i] = UInt32(1812433253) * (
                last ^ (last >> 30)
            ) + UInt32(i)
        self._index = 624

    @staticmethod
    @inline(.always)
    def _twist_word[
        width: Int
    ](
        current: SIMD[.uint32, width],
        next: SIMD[.uint32, width],
        distant: SIMD[.uint32, width],
    ) -> SIMD[.uint32, width]:
        var low = (current & UInt32(0x80000000)) | (next & UInt32(0x7FFFFFFF))
        var mask = SIMD[.uint32, width](0) - (low & UInt32(1))
        return distant ^ (low >> 1) ^ (mask & UInt32(0x9908B0DF))

    @inline(.always)
    def _twist_range[first: Int, end: Int, offset: Int, width: Int](mut self):
        comptime assert first >= 0 and end <= 623
        comptime assert first + offset >= 0 and end + offset <= 624
        comptime assert width <= abs(offset)
        comptime stop = end - (end - first) % width if width > 1 else first
        comptime if width > 1:
            var state = self._state.unsafe_ptr()
            for i in range(first, stop, width):
                # SAFETY: for each full group i+width <= end. The next
                # window ends at most at 623, the distant one inside state.
                # All reads precede the store. A negative offset refers
                # only to previously refreshed words, never to this group.
                var words = Self._twist_word[width](
                    state.unsafe_load[width=width](i),
                    state.unsafe_load[width=width](i + 1),
                    state.unsafe_load[width=width](i + offset),
                )
                state.unsafe_store[width=width](i, words)
        for i in range(stop, end):
            self._state[i] = Self._twist_word[1](
                self._state[i], self._state[i + 1], self._state[i + offset]
            )

    def _twist[width: Int = 1](mut self):
        # The largest power of two below the 227-word dependency distance.
        comptime lanes = min(width, 128)
        self._twist_range[0, 227, 397, lanes]()
        self._twist_range[227, 623, -227, lanes]()
        self._state[623] = Self._twist_word[1](
            self._state[623], self._state[0], self._state[396]
        )
        self._index = 0

    @staticmethod
    @inline(.always)
    def _temper[
        width: Int
    ](var y: SIMD[.uint32, width]) -> SIMD[.uint32, width]:
        y ^= y >> 11
        y ^= (y << 7) & UInt32(0x9D2C5680)
        y ^= (y << 15) & UInt32(0xEFC60000)
        return y ^ (y >> 18)

    def next_word(mut self) -> UInt64:
        """Return the next tempered word in O(1) amortized, O(624) on refresh.
        """
        if self._index == 624:
            self._twist()
        var y = self._state[self._index]
        self._index += 1
        return UInt64(Self._temper[1](y))

    def fill[width: Int = 1](mut self, output: MutSpan[UInt32, _]):
        """Write the next n UInt32 words, advancing exactly n draws.

        Borrow the destination exclusively. Empty output leaves the engine
        unchanged. Width one is the scalar path. The destination needs only
        scalar alignment. O(n+624) worst-case work and O(width) scratch.
        """
        comptime assert (
            width > 0 and (width & (width - 1)) == 0
        ), "MT19937 fill width must be a positive power of two"
        var offset = 0
        while offset < len(output):
            if self._index == 624:
                self._twist[width]()
            var count = min(624 - self._index, len(output) - offset)
            var blocks = count - count % width
            var src = self._state.unsafe_ptr()
            var dst = output.unsafe_ptr()
            for i in range(0, blocks, width):
                # SAFETY: i + width <= count in this state block and the
                # output span. Use scalar alignment on both pointers.
                var words = src.unsafe_load[width=width](self._index + i)
                dst.unsafe_store[width=width](
                    offset + i, Self._temper[width](words)
                )
            for i in range(blocks, count):
                output[offset + i] = Self._temper[1](
                    self._state[self._index + i]
                )
            self._index += count
            offset += count

    def discard(mut self, var count: UInt64):
        """Skip count outputs without tempering; O(count+624) worst-case work.
        """
        while count != 0:
            if self._index == 624:
                self._twist()
            var advance = min(count, UInt64(624 - self._index))
            self._index += Int(advance)
            count -= advance


def _seed_words[
    E: RandomWordEngine, //, bits: Int, count: Int
](mut source: E) -> Array[UInt64, count]:
    """Pack successive 32-bit seed-generator outputs, low word first."""
    comptime assert 1 <= bits <= 64
    comptime assert E.max_word <= UInt64(UInt32.max)
    comptime mask = bit_field_mask[.uint64, 0, bits]()
    var result = Array[UInt64, count](fill=0)
    for i in range(count):
        var value = source.next_word()
        comptime if bits > 32:
            value |= source.next_word() << 32
        result[i] = value & mask
    return result^


struct LaggedFibonacciEngine[bits: Int, long_lag: Int, short_lag: Int](
    Copyable, Movable, RandomWordEngine
):
    """Additive lagged Fibonacci integer recurrence with local ring state."""

    comptime min_word = UInt64(0)
    comptime max_word = bit_field_mask[.uint64, 0, Self.bits]()
    var _state: Array[UInt64, Self.long_lag]
    var _cursor: Int

    def __init__(out self, seed: UInt32 = 331):
        """Initialize from the minstd_rand0 seed stream in O(long_lag)."""
        comptime assert 1 <= Self.bits <= 64
        comptime assert 0 < Self.short_lag < Self.long_lag
        self._state = Array[UInt64, Self.long_lag](fill=0)
        self._cursor = 0
        self.seed(seed)

    def seed(mut self, value: UInt32 = 331):
        """Reset local state and cursor; O(long_lag) work."""
        var engine = LinearCongruentialEngine[16807, 0, 2147483647](
            UInt64(value)
        )
        self._state = _seed_words[Self.bits, Self.long_lag](engine)
        self._cursor = 0

    def next_word(mut self) -> UInt64:
        """Advance and return the next word in O(1) worst-case work."""
        var short_index = (
            self._cursor + (Self.long_lag - Self.short_lag) if self._cursor
            < Self.short_lag else self._cursor - Self.short_lag
        )
        var value = (
            self._state[self._cursor] + self._state[short_index]
        ) & Self.max_word
        self._state[self._cursor] = value
        self._cursor += 1
        if self._cursor == Self.long_lag:
            self._cursor = 0
        return value

    def discard(mut self, var count: UInt64):
        """Advance count steps in O(count) time and constant scratch."""
        while count != 0:
            _ = self.next_word()
            count -= 1


struct SubtractWithCarryEngine[bits: Int, long_lag: Int, short_lag: Int](
    Copyable, Movable, RandomWordEngine
):
    """Integer subtract-with-carry recurrence with local ring state."""

    comptime min_word = UInt64(0)
    comptime max_word = bit_field_mask[.uint64, 0, Self.bits]()
    var _state: Array[UInt64, Self.long_lag]
    var _cursor: Int
    var _carry: UInt64

    def __init__(out self, seed: UInt32 = 19780503):
        """Initialize from the Boost-matching seed recurrence in O(long_lag)."""
        comptime assert 1 <= Self.bits <= 64
        comptime assert 0 < Self.short_lag < Self.long_lag
        self._state = Array[UInt64, Self.long_lag](fill=0)
        self._cursor = 0
        self._carry = 0
        self.seed(seed)

    def seed(mut self, value: UInt32 = 19780503):
        """Reset state, cursor and carry in O(long_lag) word operations."""
        var engine = LinearCongruentialEngine[40014, 0, 2147483563](
            UInt64(19780503 if value == 0 else value)
        )
        self._state = _seed_words[Self.bits, Self.long_lag](engine)
        self._cursor = 0
        self._carry = UInt64(self._state[Self.long_lag - 1] == 0)

    def next_word(mut self) -> UInt64:
        """Subtract the oldest word and carry from the shorter-lag word."""
        var short_index = (
            self._cursor + (Self.long_lag - Self.short_lag) if self._cursor
            < Self.short_lag else self._cursor - Self.short_lag
        )
        var old = self._state[self._cursor]
        var recent = self._state[short_index]
        var value = (recent - old - self._carry) & Self.max_word
        self._carry = UInt64(
            recent < old or (recent == old and self._carry != 0)
        )
        self._state[self._cursor] = value
        self._cursor += 1
        if self._cursor == Self.long_lag:
            self._cursor = 0
        return value

    def discard(mut self, var count: UInt64):
        """Advance count steps in O(count) time and constant scratch."""
        while count != 0:
            _ = self.next_word()
            count -= 1


struct DiscardBlockEngine[
    E: RandomWordEngine & Copyable & Deinitable, total: Int, used: Int
](Copyable, Movable, RandomWordEngine):
    """Return the leading used draws of each block of total base draws."""

    comptime min_word = Self.E.min_word
    comptime max_word = Self.E.max_word
    var _base: Self.E
    var _phase: Int

    def __init__(out self, var base: Self.E):
        """Take ownership of base with no draws; start at a block boundary."""
        comptime assert 0 < Self.used <= Self.total
        self._base = base^
        self._phase = 0

    def next_word(mut self) -> UInt64:
        """Draw once, or total-used+1 times at a block transition."""
        comptime if Self.total != Self.used:
            if self._phase == Self.used:
                for _ in range(Self.total - Self.used):
                    _ = self._base.next_word()
                self._phase = 0
            self._phase += 1
        return self._base.next_word()

    def discard(mut self, var count: UInt64):
        """Advance count output steps with constant additional space."""
        while count != 0:
            _ = self.next_word()
            count -= 1

    def base(self) -> ref[self._base] Self.E:
        """Borrow immutable base state; valid for the duration of the borrow."""
        return self._base


def _bit_chunks[bits: Int, cardinality: _Wide]() -> Int:
    var r = cardinality
    var m = 0
    while r > 1:
        r >>= 1
        m += 1
    var n = (bits + m - 1) // m
    var width = bits // n
    var unit = _Wide(1) << _Wide(width)
    var accepted = (cardinality // unit) * unit
    if cardinality - accepted > accepted // _Wide(n):
        n += 1
    return n


def _random_chunk[E: RandomWordEngine, //, width: Int](mut source: E) -> UInt64:
    comptime cardinality = _Wide(E.max_word) - _Wide(E.min_word) + 1
    comptime unit = _Wide(1) << _Wide(width)
    comptime accepted = (cardinality // unit) * unit
    comptime mask = bit_field_mask[.uint64, 0, width]()
    comptime if accepted == cardinality:
        return (source.next_word() - E.min_word) & mask
    else:
        while True:
            var value = source.next_word() - E.min_word
            if value < UInt64(accepted):
                return value & mask


def random_bits[E: RandomWordEngine, //, bits: Int](mut source: E) -> UInt64:
    """Consume independent uniform source words to pack bits unbiasedly.

    Require 1<=bits<=64 and a source with at least two possible words.
    Rejection balances chunk sizes. Expected at most twice the chunk count
    draws; no finite worst case for arbitrary source streams. O(1) scratch,
    mutates only source. Uniformity depends on independent uniform source.
    """
    comptime assert E.min_word < E.max_word
    comptime assert 1 <= bits <= 64
    comptime cardinality = _Wide(E.max_word) - _Wide(E.min_word) + 1
    comptime n = _bit_chunks[bits, cardinality]()
    comptime w = bits // n
    comptime n0 = n - bits % n
    comptime if n == 1:
        return _random_chunk[bits](source)
    else:
        var result = UInt64(0)
        for _ in range(n0):
            result = (result << UInt64(w)) | _random_chunk[w](source)
        comptime if n0 < n:
            for _ in range(n - n0):
                result = (result << UInt64(w + 1)) | _random_chunk[w + 1](
                    source
                )
        return result


struct IndependentBitsEngine[
    E: RandomWordEngine & Copyable & Deinitable, bits: Int
](Copyable, Movable, RandomWordEngine):
    """Pack unbiased chunks from an owned independent uniform source."""

    comptime min_word = UInt64(0)
    comptime max_word = bit_field_mask[.uint64, 0, Self.bits]()
    var _base: Self.E

    def __init__(out self, var base: Self.E):
        """Take ownership without drawing; require a nonconstant source."""
        comptime assert Self.E.min_word < Self.E.max_word
        comptime assert 1 <= Self.bits <= 64
        self._base = base^

    def next_word(mut self) -> UInt64:
        """Draw uniform bits; expected at most twice the chunk count draws."""
        return random_bits[Self.bits](self._base)

    def discard(mut self, var count: UInt64):
        """Advance count output steps; random draw count, constant scratch."""
        while count != 0:
            _ = self.next_word()
            count -= 1

    def base(self) -> ref[self._base] Self.E:
        """Borrow immutable base state."""
        return self._base


struct ShuffleOrderEngine[
    E: RandomWordEngine & Copyable & Deinitable, capacity: Int
](Copyable, Movable, RandomWordEngine):
    """Shuffle one base stream through a fixed-size table."""

    comptime min_word = Self.E.min_word
    comptime max_word = Self.E.max_word
    comptime _cardinality = _Wide(Self.max_word) - _Wide(Self.min_word) + 1
    var _base: Self.E
    var _table: Array[UInt64, Self.capacity]
    var _selector: UInt64

    def __init__(out self, var base: Self.E):
        """Take ownership, consuming capacity+1 base draws."""
        comptime assert Self.capacity > 0
        comptime assert Self.min_word <= Self.max_word
        self._base = base^
        self._table = Array[UInt64, Self.capacity](fill=0)
        self._selector = 0
        for i in range(Self.capacity):
            self._table[i] = self._base.next_word()
        self._selector = self._base.next_word()

    def next_word(mut self) -> UInt64:
        """Draw one replacement and return the selected old word; O(1)."""
        var offset = self._selector - Self.min_word
        var index = 0
        comptime if Self.capacity == 1:
            pass
        elif Self._cardinality <= _Wide(UInt64.max) and (
            Self._cardinality - 1
        ) <= _Wide(UInt64.max) // _Wide(Self.capacity):
            index = Int(
                offset * UInt64(Self.capacity) // UInt64(Self._cardinality)
            )
        else:
            index = Int(
                _Wide(offset) * _Wide(Self.capacity) // Self._cardinality
            )
        self._selector = self._table[index]
        self._table[index] = self._base.next_word()
        return self._selector

    def discard(mut self, var count: UInt64):
        """Skip count output steps in O(count) time and constant scratch."""
        while count != 0:
            _ = self.next_word()
            count -= 1

    def base(self) -> ref[self._base] Self.E:
        """Borrow immutable base state."""
        return self._base


def _word_mask(var upper: UInt64) -> UInt64:
    upper |= upper >> 1
    upper |= upper >> 2
    upper |= upper >> 4
    upper |= upper >> 8
    upper |= upper >> 16
    upper |= upper >> 32
    return upper


struct XorCombineEngine[
    E1: RandomWordEngine & Copyable & Deinitable,
    E2: RandomWordEngine & Copyable & Deinitable,
    shift1: Int,
    shift2: Int,
](Copyable, Movable, RandomWordEngine):
    """XOR two independently owned shifted streams; bounds are conservative.

    Source correlation and shifts may produce a nonuniform output. Sampling
    policies require the caller to establish the relevant uniformity law.
    """

    comptime min_word = UInt64(0)
    comptime max_word = (
        _word_mask(Self.E1.max_word) << UInt64(Self.shift1)
    ) | (_word_mask(Self.E2.max_word) << UInt64(Self.shift2))
    var _first: Self.E1
    var _second: Self.E2

    def __init__(out self, var first: Self.E1, var second: Self.E2):
        """Take ownership without drawing; require both shifts in [0,63]."""
        comptime assert 0 <= Self.shift1 < 64
        comptime assert 0 <= Self.shift2 < 64
        self._first = first^
        self._second = second^

    def next_word(mut self) -> UInt64:
        """Consume exactly one draw per base and return their shifted XOR."""
        return (self._first.next_word() << UInt64(Self.shift1)) ^ (
            self._second.next_word() << UInt64(Self.shift2)
        )

    def discard(mut self, var count: UInt64):
        """Advance count steps in O(count) time and constant scratch."""
        while count != 0:
            _ = self.next_word()
            count -= 1

    def first(self) -> ref[self._first] Self.E1:
        """Borrow immutable first engine."""
        return self._first

    def second(self) -> ref[self._second] Self.E2:
        """Borrow immutable second engine."""
        return self._second
