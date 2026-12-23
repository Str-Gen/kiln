"""Local reproducible integer random engines."""

from .integer_factors import _gcd_unsigned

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
    def _twist_word(current: UInt32, next: UInt32, distant: UInt32) -> UInt32:
        var low = (current & UInt32(0x80000000)) | (next & UInt32(0x7FFFFFFF))
        var mask = UInt32(0) - (low & UInt32(1))
        return distant ^ (low >> 1) ^ (mask & UInt32(0x9908B0DF))

    def _twist(mut self):
        for i in range(227):
            self._state[i] = Self._twist_word(
                self._state[i], self._state[i + 1], self._state[i + 397]
            )
        for i in range(227, 623):
            self._state[i] = Self._twist_word(
                self._state[i], self._state[i + 1], self._state[i - 227]
            )
        self._state[623] = Self._twist_word(
            self._state[623], self._state[0], self._state[396]
        )
        self._index = 0

    def next_word(mut self) -> UInt64:
        """Return the next tempered word; O(1) amortized, O(624) block refresh.
        """
        if self._index == 624:
            self._twist()
        var y = self._state[self._index]
        self._index += 1
        y ^= y >> 11
        y ^= (y << 7) & UInt32(0x9D2C5680)
        y ^= (y << 15) & UInt32(0xEFC60000)
        y ^= y >> 18
        return UInt64(y)

    def discard(mut self, var count: UInt64):
        """Skip count outputs without tempering; O(count+624) worst-case work.
        """
        while count != 0:
            if self._index == 624:
                self._twist()
            var advance = min(count, UInt64(624 - self._index))
            self._index += Int(advance)
            count -= advance
