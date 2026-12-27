"""Reproducible word streams for simulation. See docs/random-words.md."""
from std.bit import rotate_bits_left
from std.collections import MutSpan
from std.math import iota
from .random_engines import RandomWordEngine

comptime _STEP = UInt64(0x9E3779B97F4A7C15)
comptime _DEFAULT = UInt64(0xA164B43C8F634A13)


def _check_width[w: Int]():
    comptime assert w in (1, 2, 4, 8), "invalid word stream width"


@inline(.always)
def _mix[w: Int](x: SIMD[.uint64, w]) -> SIMD[.uint64, w]:
    var a = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9
    var b = (a ^ (a >> 27)) * 0x94D049BB133111EB
    return b ^ (b >> 31)


struct SplitMix64(Copyable, Movable, RandomWordEngine):
    """Own one wrapping 64-bit counter. Copies resume at the same position.

    A zero seed selects Boost.Random's default state. Only construction
    maps zero to a different state. Use for simulation and sampling.
    """

    comptime min_word = UInt64(0)
    comptime max_word = UInt64.max
    var _state: UInt64

    def __init__(out self, seed: UInt64 = 0):
        """Begin at seed, using the default state for zero."""
        self._state = _DEFAULT if seed == 0 else seed

    def next_word(mut self) -> UInt64:
        """Advance by one word in constant time."""
        self._state += _STEP
        return _mix[1](self._state)

    def discard(mut self, n: UInt64):
        """Skip n words in constant time, including counter wraparound."""
        self._state += n * _STEP

    def fill[width: Int = 1](mut self, output: MutSpan[UInt64, _]):
        """Write consecutive words exactly as n next_word calls, then resume.

        O(n) work and O(width) scratch. Use 1, 2, 4 or 8 lanes.
        No reference escapes and empty output preserves the state.
        """
        _check_width[width]()
        var i = 0
        comptime if width > 1:
            var offsets = iota[.uint64, width](UInt64(1)) * _STEP
            while len(output) - i >= width:
                var v = _mix[width](offsets + self._state)
                # SAFETY: the span has at least width units at i.
                output.unsafe_ptr().unsafe_store[width=width](i, v)
                self.discard(UInt64(width))
                i += width
        while i < len(output):
            output[i] = self.next_word()
            i += 1


struct Xoshiro256[width: Int = 1](
    Copyable, Movable, RandomWordEngine where width == 1
):
    """One 256-bit state per lane, with interchangeable output transforms.

    Pass one seed per lane. A row is one draw from each stream. Identical
    seeds give identical streams. Copies are independent snapshots. Each
    method advances all lanes exactly once per output row. Use for simulation.
    """

    comptime min_word = UInt64(0)
    comptime max_word = UInt64.max
    comptime Words = SIMD[.uint64, Self.width]
    comptime Samples = SIMD[.float64, Self.width]

    var _a: Self.Words
    var _b: Self.Words
    var _c: Self.Words
    var _d: Self.Words

    def __init__(out self, seeds: Self.Words):
        """Seed each lane from four consecutive SplitMix64 words."""
        _check_width[Self.width]()
        var x = seeds.eq(0).select(Self.Words(_DEFAULT), seeds)
        x += _STEP
        self._a = _mix[Self.width](x)
        x += _STEP
        self._b = _mix[Self.width](x)
        x += _STEP
        self._c = _mix[Self.width](x)
        x += _STEP
        self._d = _mix[Self.width](x)

    @inline(.always)
    def _advance(mut self):
        var c = self._c ^ self._a
        var d = self._d ^ self._b
        self._c = c ^ (self._b << 17)
        self._b ^= c
        self._a ^= d
        self._d = rotate_bits_left[45](d)

    def next_pp(mut self) -> Self.Words:
        """Return the xoshiro256++ row before advancing the state."""
        var outp = rotate_bits_left[23](self._a + self._d) + self._a
        self._advance()
        return outp

    def next_word(mut self) -> UInt64 where Self.width == 1:
        """Use plus-plus for the scalar RandomWordEngine interface."""
        return self.next_pp()[0]

    def next_ss(mut self) -> Self.Words:
        """Return the xoshiro256** row before advancing the state."""
        var outp = rotate_bits_left[7](self._b * 5) * 9
        self._advance()
        return outp

    def next_double(mut self) -> Self.Samples:
        """Return the high 53 bits of each xoshiro256+ word scaled to [0,1)."""
        var bits = (self._a + self._d) >> 11
        self._advance()
        return bits.cast[DType.float64]() * (1.0 / 9007199254740992.0)

    def fill_pp(mut self, rows: MutSpan[Self.Words, _]):
        """Write exactly len(rows) plus-plus draws, retaining no reference."""
        for i in range(len(rows)):
            rows[i] = self.next_pp()

    def fill_ss(mut self, rows: MutSpan[Self.Words, _]):
        """Write exactly len(rows) star-star draws, retaining no reference."""
        var i = 0
        # Unrolling keeps the four scalar state words in separate registers.
        comptime if Self.width == 1:
            while len(rows) - i >= 4:
                comptime for j in range(4):
                    rows[i + j] = self.next_ss()
                i += 4
        while i < len(rows):
            rows[i] = self.next_ss()
            i += 1

    def fill_double(mut self, rows: MutSpan[Self.Samples, _]):
        """Write exactly len(rows) binary64 draws, retaining no reference."""
        for i in range(len(rows)):
            rows[i] = self.next_double()
