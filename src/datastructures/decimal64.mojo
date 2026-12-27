"""Finite decimal64 arithmetic with nearest-even rounding in base ten."""


from std.bit import count_leading_zeros
from std.builtin.globals import global_constant


enum Decimal64Error(Equatable, ImplicitlyCopyable, Writable):
    """Invalid finite input, result or requested quantum."""

    case invalid_syntax
    case overflow
    case invalid_quantum
    case precision


comptime _MIN_Q = -398
comptime _MAX_Q = 369
comptime _CAP = 10000000000000000


def _powers() -> Array[Int128, 39]:
    var p = Array[Int128, 39](fill=1)
    for i in range(1, 39):
        p[i] = p[i - 1] * 10
    return p^


comptime _POWERS = _powers()


@inline(.always)
def _pow10(n: Int) -> Int128:
    return global_constant[_POWERS]()[n]


@inline(.always)
def _digits(x: Int128) -> Int:
    # For 0 < x < 10^38, floor(log2(x)) is between 0 and 126.
    # This lower estimate of log10(x) is less than one away.
    var bit = 127 - Int(count_leading_zeros(UInt128(x)))
    var n = 1 + ((bit * 1233) >> 12)
    return n + Int(x >= _pow10(n))


def _rounded(x: Int128, drop: Int, sticky: Bool = False) -> Int128:
    # x is nonnegative. sticky represents additional nonzero trailing
    # digits below the low place of x and can only break an exact tie.
    if drop <= 0:
        return x
    if drop > 38:
        return 0
    var scale = _pow10(drop)
    var q = x // scale
    var r = x - q * scale
    var half = scale // 2
    if r > half or (r == half and (sticky or Bool(q & 1))):
        q += 1
    return q


def _compare(a: Int, ea: Int, b: Int, eb: Int) -> Int128:
    if ea == eb or a == 0 or b == 0:
        return Int128(a - b)
    var gap = ea - eb
    if gap >= 16:
        return Int128(a)
    if gap <= -16:
        return -Int128(b)
    if gap > 0:
        return Int128(a) * _pow10(gap) - Int128(b)
    return Int128(a) - Int128(b) * _pow10(-gap)


struct Decimal64(Comparable, ImplicitlyCopyable, Writable):
    """Finite coefficient times ten to an integral exponent.

    Store at most 16 digits with quantum exponent -398 through 369.
    Round once to nearest, breaking ties toward even. Zero has a
    scale but no sign. Overflow raises instead of creating infinity.
    Arithmetic uses bounded, allocation-free temporaries.
    """

    var _c: Int
    var _e: Int

    def __init__(
        out self, coefficient: Int = 0, exponent: Int = 0
    ) raises Decimal64Error:
        """Round an integer coefficient at a given decimal exponent."""
        self = Self._pack(Int128(coefficient), exponent)

    def __init__(out self, *, _coefficient: Int, _exponent: Int):
        self._c = _coefficient
        self._e = _exponent

    @staticmethod
    def _pack(
        c: Int128, var e: Int, sticky: Bool = False
    ) raises Decimal64Error -> Self:
        if _MIN_Q <= e <= _MAX_Q and -_CAP < c < _CAP:
            return Self(_coefficient=Int(c), _exponent=e)
        if c == 0 or e < -436:
            return Self(_coefficient=0, _exponent=max(_MIN_Q, min(e, _MAX_Q)))
        if e > 384:
            raise Decimal64Error.overflow
        # The magnitude is below 10^38. Drop excess precision and
        # out-of-range fractional digits in the same rounding step.
        var mag = -c if c < 0 else c
        var remove = max(_digits(mag) - 16, _MIN_Q - e)
        if remove > 0:
            mag = _rounded(mag, remove, sticky)
            e += remove
        if mag == _CAP:
            mag //= 10
            e += 1
        if e > _MAX_Q:
            if e > 384:
                raise Decimal64Error.overflow
            mag *= _pow10(e - _MAX_Q)
            if mag >= _CAP:
                raise Decimal64Error.overflow
            e = _MAX_Q
        return Self(_coefficient=Int(-mag if c < 0 else mag), _exponent=e)

    def coefficient(self) -> Int:
        """Return the signed coefficient, including significant trailing zeros.
        """
        return self._c

    def exponent(self) -> Int:
        """Return the base-ten power of the least significant digit."""
        return self._e

    def __eq__(self, other: Self) -> Bool:
        """Test numeric equality without requiring equal exponents."""
        return _compare(self._c, self._e, other._c, other._e) == 0

    def __lt__(self, other: Self) -> Bool:
        """Order by exact numeric value regardless of scale."""
        return _compare(self._c, self._e, other._c, other._e) < 0

    def __neg__(self) -> Self:
        """Return the additive inverse at the same scale."""
        return Self(_coefficient=-self._c, _exponent=self._e)

    def _aligned(self, other: Self) raises Decimal64Error -> Self:
        # self has the coarser scale. Keep the finer exponent when
        # possible, including on exact cancellation.
        if self._c == 0:
            return other
        var gap = self._e - other._e
        var high = Int128(self._c)
        if gap >= 18:
            var pad = 16 - _digits(Int128(abs(self._c)))
            high *= _pow10(pad)
            gap -= pad
            if gap >= 18:
                # The remaining term is below 0.01 unit. Even immediately
                # below a power of ten, the midpoint is 0.05 unit away.
                return Self(_coefficient=Int(high), _exponent=self._e - pad)
        return Self._pack(high * _pow10(gap) + Int128(other._c), other._e)

    def __add__(self, other: Self) raises Decimal64Error -> Self:
        """Add at the finer scale and round only the final value."""
        if self._e >= other._e:
            return self._aligned(other)
        return other._aligned(self)

    def __sub__(self, other: Self) raises Decimal64Error -> Self:
        """Subtract at the finer scale and round only the final value."""
        return self + (-other)

    def quantize(self, exponent: Int) raises Decimal64Error -> Self:
        """Round to an explicit quantum, rejecting unrepresentable scales."""
        if exponent < _MIN_Q or exponent > _MAX_Q:
            raise Decimal64Error.invalid_quantum
        var shift = exponent - self._e
        if not self._c or not shift:
            return Self(_coefficient=self._c, _exponent=exponent)
        var mag = Int128(abs(self._c))
        if shift < 0:
            if shift <= -16:
                raise Decimal64Error.precision
            mag *= _pow10(-shift)
            if mag >= _CAP:
                raise Decimal64Error.precision
        elif shift > 16:
            mag = 0
        else:
            # At most sixteen digits remain. One machine word suffices
            # for the positive coefficient, divisor and doubled remainder.
            var x = UInt64(mag)
            var scale = UInt64(_pow10(shift))
            var q = x // scale
            var twice = 2 * (x - q * scale)
            mag = Int128(q) + Int128(
                twice > scale or (twice == scale and Bool(q & 1))
            )
        return Self(
            _coefficient=Int(-mag if self._c < 0 else mag), _exponent=exponent
        )

    @staticmethod
    def parse(text: StringSpan) raises Decimal64Error -> Self:
        """Read a complete signed ASCII decimal with optional exponent.

        Require at least one digit. Whitespace, separators and trailing
        bytes are errors. Linear time and constant extra space.
        """
        var raw = text.as_bytes()
        var i = 0
        var negative = False
        if i < len(raw) and (raw[i] == 45 or raw[i] == 43):
            negative = raw[i] == 45
            i += 1
        var point = False
        var seen = False
        var kept = 0
        var c = 0
        var e = 0
        var sticky = False
        while i < len(raw):
            var ch = raw[i]
            if ch == 46 and not point:
                point = True
            elif 48 <= ch <= 57:
                seen = True
                if point:
                    e -= 1
                if kept or ch != 48:
                    if kept < 17:
                        c = 10 * c + Int(ch - 48)
                        kept += 1
                    else:
                        sticky = sticky or ch != 48
                        e += 1
            else:
                break
            i += 1
        if not seen:
            raise Decimal64Error.invalid_syntax
        var combined = Int128(e)
        if i < len(raw) and (raw[i] == 69 or raw[i] == 101):
            i += 1
            var minus = False
            if i < len(raw) and (raw[i] == 45 or raw[i] == 43):
                minus = raw[i] == 45
                i += 1
            if i == len(raw):
                raise Decimal64Error.invalid_syntax
            var shift = Int128(0)
            for j in range(i, len(raw)):
                if raw[j] < 48 or raw[j] > 57:
                    raise Decimal64Error.invalid_syntax
                # No mantissa that fits a StringSpan can cancel a larger
                # exponent down into the supported finite nonzero range.
                if shift < Int128(Int.max) + 1024:
                    shift = 10 * shift + Int128(raw[j] - 48)
            combined += -shift if minus else shift
        elif i != len(raw):
            raise Decimal64Error.invalid_syntax
        var bounded = Int(max(Int128(-1000), min(combined, Int128(1000))))
        return Self._pack(Int128(-c if negative else c), bounded, sticky)

    def write_to(self, mut writer: Some[Writer]):
        """Write a decimal whose spelling preserves coefficient and scale."""
        # Plain form has at most a sign, "0.", five leading zeros and
        # sixteen digits. Scientific form needs at most 23 bytes.
        var buf = Array[UInt8, 24](fill=48)
        var pos = 24
        var mag = UInt64(abs(self._c))
        var n = _digits(Int128(mag)) if mag else 1
        var adjusted = self._e + n - 1
        var places = -self._e
        if self._e > 0 or adjusted < -6:
            var exponent = UInt(abs(adjusted))
            while exponent:
                pos -= 1
                buf[pos] = 48 + UInt8(exponent % 10)
                exponent //= 10
            if adjusted < 0:
                pos -= 1
                buf[pos] = 45
            pos -= 1
            buf[pos] = 101
            places = n - 1
        if places:
            for _ in range(places):
                pos -= 1
                buf[pos] = 48 + UInt8(mag % 10)
                mag //= 10
            pos -= 1
            buf[pos] = 46
        while True:
            pos -= 1
            buf[pos] = 48 + UInt8(mag % 10)
            mag //= 10
            if not mag:
                break
        if self._c < 0:
            pos -= 1
            buf[pos] = 45
        # SAFETY: all emitted bytes are ASCII digits or decimal syntax.
        writer.write(StringSpan(unsafe_from_utf8=Span(buf)[pos:]))
