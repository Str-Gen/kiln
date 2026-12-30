"""Extended decimal64 values. See docs/decimal-special.md."""

from std.collections import ImmSpan
from .decimal64 import (
    Decimal64,
    Decimal64Error,
    _MIN_Q,
    _MAX_Q,
    _pow10,
    _compare,
    _digits,
)


enum DecimalKind(Equatable, ImplicitlyCopyable, Writable):
    """Stored form, independent of sign and finite magnitude."""

    case finite
    case infinity
    case quiet_nan
    case signaling_nan


enum DecimalClass(Equatable, ImplicitlyCopyable, Writable):
    """Sign-independent class. Both NaN kinds remain distinct."""

    case zero
    case subnormal
    case normal
    case infinity
    case quiet_nan
    case signaling_nan


comptime _MIN_NORMAL = _MIN_Q + 15


enum DecimalSpecialError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed decimal field or diagnostic outside the 15-digit range."""

    case invalid_syntax
    case invalid_payload


def _matches(raw: ImmSpan[UInt8, _], start: Int, lower: StringSpan) -> Bool:
    # Called only for a valid start and fixed lowercase ASCII letters.
    var word = lower.as_bytes()
    if len(raw) - start < len(word):
        return False
    for i in range(len(word)):
        if (raw[start + i] | 32) != word[i]:
            return False
    return True


struct ExtendedDecimal64(ImplicitlyCopyable, Writable):
    """Immutable finite decimal64, signed infinity or signed NaN.

    Preserve the quantum of finite values, including both zeros. Keep
    NaN payloads as 0 through 10^15-1. Construction and access are O(1)
    except where stated. Values own their representation.
    """

    var _magnitude: Int
    var _exponent: Int16
    var _kind: DecimalKind
    var _negative: Bool

    def __init__(out self, value: Decimal64, *, negative_zero: Bool = False):
        """Copy the finite value. Only zero uses the optional sign."""
        var c = value.coefficient()
        self._magnitude = abs(c)
        self._exponent = Int16(value.exponent())
        self._kind = DecimalKind.finite
        self._negative = c < 0 or (c == 0 and negative_zero)

    def __init__(
        out self, *, _kind: DecimalKind, _payload: Int, _negative: Bool
    ):
        self._magnitude = _payload
        self._exponent = 0
        self._kind = _kind
        self._negative = _negative

    @staticmethod
    def zero(exponent: Int = 0, *, negative: Bool = False) -> Self:
        """Create signed zero with exponent clamped to [-398,369]."""
        var q = max(_MIN_Q, min(exponent, _MAX_Q))
        return Self(
            Decimal64(_coefficient=0, _exponent=q), negative_zero=negative
        )

    @staticmethod
    def infinity(*, negative: Bool = False) -> Self:
        """Create an infinity of the requested sign."""
        return Self(_kind=DecimalKind.infinity, _payload=0, _negative=negative)

    @staticmethod
    def nan(
        payload: Int = 0, *, negative: Bool = False, signaling: Bool = False
    ) raises DecimalSpecialError -> Self:
        """Create a NaN. Require 0 <= payload < 10^15. Default to quiet."""
        if payload < 0 or payload >= 1000000000000000:
            raise DecimalSpecialError.invalid_payload
        return Self(
            _kind=DecimalKind.signaling_nan if signaling else DecimalKind.quiet_nan,
            _payload=payload,
            _negative=negative,
        )

    def kind(self) -> DecimalKind:
        """Get the stored kind without quieting a signaling NaN."""
        return self._kind

    def is_finite(self) -> Bool:
        """Return True for zero, subnormal and normal values."""
        return self._kind == DecimalKind.finite

    def is_nan(self) -> Bool:
        """Return True for either kind of NaN, preserving any signal."""
        return (
            self._kind == DecimalKind.quiet_nan
            or self._kind == DecimalKind.signaling_nan
        )

    def is_infinite(self) -> Bool:
        """Return True only for either signed infinity."""
        return self._kind == DecimalKind.infinity

    def classify(self) -> DecimalClass:
        """Classify by magnitude, including cohorts of the smallest normal."""
        if self.is_finite():
            if self._magnitude == 0:
                return DecimalClass.zero
            var q = Int(self._exponent)
            if q < _MIN_NORMAL and self._magnitude < Int(
                _pow10(_MIN_NORMAL - q)
            ):
                return DecimalClass.subnormal
            return DecimalClass.normal
        if self.is_infinite():
            return DecimalClass.infinity
        if self._kind == DecimalKind.quiet_nan:
            return DecimalClass.quiet_nan
        return DecimalClass.signaling_nan

    def is_negative(self) -> Bool:
        """Get the sign bit, also for zero and NaNs."""
        return self._negative

    def payload(self) -> Optional[Int]:
        """Get the NaN payload, including zero, or None for other kinds."""
        if self.is_nan():
            return self._magnitude
        return None

    def _finite(self) -> Decimal64:
        # Only used for a finite kind. The magnitude and exponent came
        # from a validated finite value or the clamped zero constructor.
        return Decimal64(
            _coefficient=-self._magnitude if self._negative else self._magnitude,
            _exponent=Int(self._exponent),
        )

    def as_finite(self) -> Optional[Decimal64]:
        """Copy a finite value, dropping a zero sign. Return None otherwise."""
        if self._kind == DecimalKind.finite:
            return self._finite()
        return None

    def same_representation(self, other: Self) -> Bool:
        """Require equal kind, sign, coefficient or payload and quantum."""
        return (
            self._kind == other._kind
            and self._negative == other._negative
            and self._magnitude == other._magnitude
            and self._exponent == other._exponent
        )

    def _ordered_compare(self, other: Self) -> Int:
        # Both arguments are ordered numbers, possibly infinite.
        if self.is_infinite():
            if other.is_infinite() and self._negative == other._negative:
                return 0
            return -1 if self._negative else 1
        if other.is_infinite():
            return 1 if other._negative else -1
        var a = self._finite()
        var b = other._finite()
        var delta = _compare(
            a.coefficient(), a.exponent(), b.coefficient(), b.exponent()
        )
        return Int(delta > 0) - Int(delta < 0)

    def numeric_compare(self, other: Self) -> Optional[Int]:
        """Return -1, 0 or 1 for numerical order. Any NaN gives None.

        Both zero signs and equal values at different scales compare equal.
        Preserve both inputs, including signaling NaNs.
        """
        if self.is_nan() or other.is_nan():
            return None
        return self._ordered_compare(other)

    def total_compare(self, other: Self) -> Int:
        """Compare all stored fields. Return -1, 0 or 1 without quieting.

        Negative precedes positive. For positive tied values compare quantum
        exponents in increasing order. Positive signaling NaNs precede quiet
        NaNs after infinity, then order each kind by increasing payload.
        Reverse the order within the negative half.
        """
        if self._negative != other._negative:
            return -1 if self._negative else 1
        var direction = -1 if self._negative else 1
        if self.is_nan() or other.is_nan():
            if self.is_nan() != other.is_nan():
                return direction if self.is_nan() else -direction
            if self._kind != other._kind:
                return (
                    direction if self._kind
                    == DecimalKind.quiet_nan else -direction
                )
            return direction * (
                Int(self._magnitude > other._magnitude)
                - Int(self._magnitude < other._magnitude)
            )
        var order = self._ordered_compare(other)
        if order:
            return order
        return direction * (
            Int(self._exponent > other._exponent)
            - Int(self._exponent < other._exponent)
        )

    def __neg__(self) -> Self:
        """Return a copy with the sign reversed, preserving every other field.
        """
        var x = self
        x._negative = not self._negative
        return x

    @staticmethod
    def _invalid() -> Self:
        return Self(_kind=DecimalKind.quiet_nan, _payload=0, _negative=False)

    @staticmethod
    def _propagate(*args: Self) -> Self:
        # Prefer the first signal, otherwise the first quiet diagnostic.
        for x in args:
            if x._kind == DecimalKind.signaling_nan:
                return Self(
                    _kind=DecimalKind.quiet_nan,
                    _payload=x._magnitude,
                    _negative=x._negative,
                )
        for x in args:
            if x._kind == DecimalKind.quiet_nan:
                return x
        return Self._invalid()

    def _is_zero(self) -> Bool:
        return self.is_finite() and self._magnitude == 0

    def _ordered_sum(self, other: Self) -> Self:
        if self.is_infinite():
            if other.is_infinite() and self._negative != other._negative:
                return Self._invalid()
            return self
        if other.is_infinite():
            return other
        try:
            return Self(
                self._finite() + other._finite(),
                negative_zero=self._negative and other._negative,
            )
        except:
            # Only same-sign operands can overflow a finite sum.
            return Self.infinity(negative=self._negative)

    def __add__(self, other: Self) -> Self:
        """Add once at decimal64 precision. Opposite infinities give NaN.

        Exact cancellation gives +0, except a sum of two negative zeros.
        Preserve the first signaling diagnostic or else the first quiet one.
        """
        if self.is_nan() or other.is_nan():
            return Self._propagate(self, other)
        return self._ordered_sum(other)

    def __sub__(self, other: Self) -> Self:
        """Subtract as addition of the opposite after propagating NaNs.

        A NaN in the second operand retains its original sign.
        """
        if self.is_nan() or other.is_nan():
            return Self._propagate(self, other)
        return self._ordered_sum(-other)

    def __mul__(self, other: Self) -> Self:
        """Multiply with exclusive-or sign, also at underflow or overflow.

        Propagate diagnostics first. Zero times infinity gives a quiet NaN.
        """
        if self.is_nan() or other.is_nan():
            return Self._propagate(self, other)
        var negative = self._negative != other._negative
        if self.is_infinite() or other.is_infinite():
            if self._is_zero() or other._is_zero():
                return Self._invalid()
            return Self.infinity(negative=negative)
        try:
            return Self(
                self._finite() * other._finite(), negative_zero=negative
            )
        except:
            return Self.infinity(negative=negative)

    def __truediv__(self, other: Self) -> Self:
        """Divide with exclusive-or sign, after propagating diagnostics.

        Zero over zero and infinity over infinity give a quiet NaN.
        Other zero divisors give infinity. A finite numerator over
        infinity gives signed zero at the finest exponent.
        """
        if self.is_nan() or other.is_nan():
            return Self._propagate(self, other)
        var negative = self._negative != other._negative
        if other.is_infinite():
            if self.is_infinite():
                return Self._invalid()
            return Self.zero(_MIN_Q, negative=negative)
        if other._is_zero():
            if self._is_zero():
                return Self._invalid()
            return Self.infinity(negative=negative)
        if self.is_infinite():
            return Self.infinity(negative=negative)
        try:
            return Self(
                self._finite() / other._finite(), negative_zero=negative
            )
        except:
            # A zero divisor was already excluded.
            return Self.infinity(negative=negative)

    def _negative_fused_zero(self, multiplier: Self, addend: Self) -> Bool:
        # Only called after a finite fused result rounded to zero. Recover
        # the sign of the exact sum, resolving opposite-sign ties to +0.
        var sign = self._negative != multiplier._negative
        if sign == addend._negative:
            return sign
        var product = Int128(self._magnitude) * Int128(multiplier._magnitude)
        var add = Int128(addend._magnitude)
        if product == 0:
            return add != 0 and addend._negative
        if add == 0:
            return sign
        var p = _digits(product)
        var a = _digits(add)
        var left = Int(self._exponent) + Int(multiplier._exponent) + p
        var right = Int(addend._exponent) + a
        if left != right:
            return sign if left > right else addend._negative
        # Equal leading powers require at most 32 digits of alignment.
        if p < a:
            product *= _pow10(a - p)
        elif a < p:
            add *= _pow10(p - a)
        if product == add:
            return False
        return sign if product > add else addend._negative

    def fma(self, multiplier: Self, addend: Self) -> Self:
        """Round the exact product plus addend once. Propagate NaNs first.

        Zero times infinity or opposing infinite terms give quiet NaN.
        A finite product can cancel a large addend before overflow.
        """
        if self.is_nan() or multiplier.is_nan() or addend.is_nan():
            return Self._propagate(self, multiplier, addend)
        if self.is_infinite() or multiplier.is_infinite():
            var product = self * multiplier
            if product.is_nan():
                return product
            return product._ordered_sum(addend)
        if addend.is_infinite():
            return addend
        try:
            var x = self._finite().fma(multiplier._finite(), addend._finite())
            if x.coefficient() == 0:
                return Self(
                    x,
                    negative_zero=self._negative_fused_zero(multiplier, addend),
                )
            return Self(x)
        except:
            # A finite addend alone cannot cross the overflow boundary.
            return Self.infinity(
                negative=self._negative != multiplier._negative
            )

    @staticmethod
    def parse(text: StringSpan) raises DecimalSpecialError -> Self:
        """Parse a complete signed decimal, inf, infinity, nan or snan.

        Accept either case and up to 15 payload digits after nan or snan.
        Reject empty and malformed inputs. Finite overflow gives signed
        infinity. O(bytes) worst-case work, O(1) scratch, no retained borrow.
        """
        var raw = text.as_bytes()
        var negative = len(raw) > 0 and raw[0] == 45
        var start = Int(negative or (len(raw) > 0 and raw[0] == 43))
        var n = len(raw) - start
        if (n == 3 and _matches(raw, start, "inf")) or (
            n == 8 and _matches(raw, start, "infinity")
        ):
            return Self.infinity(negative=negative)
        var signal = _matches(raw, start, "snan")
        if signal or _matches(raw, start, "nan"):
            start += 3 + Int(signal)
            if len(raw) - start > 15:
                raise DecimalSpecialError.invalid_payload
            var payload = 0
            for i in range(start, len(raw)):
                if raw[i] < 48 or raw[i] > 57:
                    raise DecimalSpecialError.invalid_syntax
                payload = 10 * payload + Int(raw[i]) - 48
            return Self.nan(payload, negative=negative, signaling=signal)
        try:
            return Self(Decimal64.parse(text), negative_zero=negative)
        except e:
            if e == Decimal64Error.overflow:
                return Self.infinity(negative=negative)
            raise DecimalSpecialError.invalid_syntax

    def write_to(self, mut writer: Some[Writer]):
        """Append a round-trippable spelling, omitting a zero NaN payload."""
        if self._kind == DecimalKind.finite:
            if self._negative and not self._magnitude:
                writer.write("-")
            writer.write(self._finite())
            return
        if self._negative:
            writer.write("-")
        if self._kind == DecimalKind.infinity:
            writer.write("Infinity")
            return
        if self._kind == DecimalKind.signaling_nan:
            writer.write("s")
        writer.write("NaN")
        if self._magnitude:
            writer.write(self._magnitude)


@fieldwise_init
struct DecimalClassCounts(ImplicitlyCopyable):
    """One exact count for each decimal class, independent of sign."""

    var zeros: Int
    var subnormals: Int
    var normals: Int
    var infinities: Int
    var quiet_nans: Int
    var signaling_nans: Int

    def _add(mut self, c: DecimalClass):
        if c == DecimalClass.normal:
            self.normals += 1
        elif c == DecimalClass.zero:
            self.zeros += 1
        elif c == DecimalClass.subnormal:
            self.subnormals += 1
        elif c == DecimalClass.infinity:
            self.infinities += 1
        elif c == DecimalClass.quiet_nan:
            self.quiet_nans += 1
        else:
            self.signaling_nans += 1


def decimal_class_counts[
    width: Int = 1
](values: ImmSpan[ExtendedDecimal64, _]) -> DecimalClassCounts:
    """Count classes in O(n) time and O(width) space, allocating nothing.

    Accept width 1 (scalar), 2, 4, 8 or 16. Borrow without modification,
    return zeros on empty input, and keep both NaN classes distinct.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid decimal class width"
    var counts = DecimalClassCounts(0, 0, 0, 0, 0, 0)
    var i = 0
    comptime if width > 1:
        comptime V = SIMD[.int, width]
        comptime M = SIMD[.bool, width]
        var zero = V(0)
        var normal = V(0)
        var subnormal = V(0)
        var infinity = V(0)
        var quiet = V(0)
        while len(values) - i >= width:
            var mag = V(0)
            var threshold = V(0)
            var finite = M(fill=False)
            var inf = M(fill=False)
            var qnan = M(fill=False)
            comptime for lane in range(width):
                var x = values[i + lane]
                mag[lane] = x._magnitude
                threshold[lane] = Int(
                    _pow10(max(0, _MIN_NORMAL - Int(x._exponent)))
                )
                finite[lane] = x.is_finite()
                inf[lane] = x.is_infinite()
                qnan[lane] = x._kind == DecimalKind.quiet_nan
            zero += (finite & mag.eq(0)).cast[.int]()
            normal += (finite & mag.ge(threshold)).cast[.int]()
            subnormal += (finite & mag.gt(0) & mag.lt(threshold)).cast[.int]()
            infinity += inf.cast[.int]()
            quiet += qnan.cast[.int]()
            i += width
        counts.zeros = Int(zero.reduce_add())
        counts.normals = Int(normal.reduce_add())
        counts.subnormals = Int(subnormal.reduce_add())
        counts.infinities = Int(infinity.reduce_add())
        counts.quiet_nans = Int(quiet.reduce_add())
        counts.signaling_nans = (
            i
            - counts.zeros
            - counts.normals
            - counts.subnormals
            - counts.infinities
            - counts.quiet_nans
        )
    while i < len(values):
        counts._add(values[i].classify())
        i += 1
    return counts
