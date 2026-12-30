"""Saturating arithmetic, rounded quotients and midpoints for 128-bit words."""
from std.bit import count_leading_zeros, count_trailing_zeros
from std.memory import bitcast


enum WideIntegerError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid divisor or unrepresentable 128-bit result."""

    case division_by_zero
    case overflow


enum DivisionRounding(Equatable, ImplicitlyCopyable, Writable):
    """Choose a quotient direction or the tie rule for nearest rounding."""

    case toward_zero
    case away_zero
    case down
    case up
    case euclidean
    case nearest_zero
    case nearest_away
    case nearest_down
    case nearest_up
    case nearest_even
    case nearest_odd


@fieldwise_init
struct UnsignedResidual(ImplicitlyCopyable):
    """Exact signed remainder of an unsigned division with rounding.

    The largest magnitude can exceed Int128.max. Zero is nonnegative.
    """

    var negative: Bool
    var magnitude: UInt128

    def wrapped(self) -> UInt128:
        """Return the residual modulo 2^128."""
        return UInt128(0) - self.magnitude if self.negative else self.magnitude


def _check[d: DType]():
    comptime assert (
        d == DType.uint128 or d == DType.int128
    ), "expected a signed or unsigned 128-bit word"


def saturating_add[
    d: DType, w: SIMDLength, //
](x: SIMD[d, w], y: SIMD[d, w]) -> SIMD[d, w]:
    """Clamp each exact sum to the signed or unsigned 128-bit range."""
    _check[d]()
    var result = x + y
    comptime if d == DType.uint128:
        return result.lt(x).select(SIMD[d, w](Scalar[d].max), result)
    else:
        var overflow = ((x ^ result) & (y ^ result)).lt(0)
        var bound = x.lt(0).select(
            SIMD[d, w](Scalar[d].min), SIMD[d, w](Scalar[d].max)
        )
        return overflow.select(bound, result)


def saturating_subtract[
    d: DType, w: SIMDLength, //
](x: SIMD[d, w], y: SIMD[d, w]) -> SIMD[d, w]:
    """Clamp each exact difference to the corresponding 128-bit range."""
    _check[d]()
    var result = x - y
    comptime if d == DType.uint128:
        return x.lt(y).select(SIMD[d, w](0), result)
    else:
        var overflow = ((x ^ y) & (x ^ result)).lt(0)
        var bound = x.lt(0).select(
            SIMD[d, w](Scalar[d].min), SIMD[d, w](Scalar[d].max)
        )
        return overflow.select(bound, result)


def _magnitude(value: Int128) -> UInt128:
    var raw = bitcast[.uint128](value)
    return UInt128(0) - raw if value < 0 else raw


def _signed(value: UInt128, negative: Bool) -> Int128:
    return bitcast[.int128](UInt128(0) - value if negative else value)


def _product[single: Bool](x: UInt128, y: UInt128, limit: UInt128) -> UInt128:
    comptime if not single:
        # Keep independent lanes compact. Large unrolled branch
        # trees cost more than a guarded bound check per lane.
        if y and x > limit // y:
            return limit
        return x * y
    # Two nonzero high halves force a product above the unsigned
    # ceiling. Otherwise at most one cross term contributes.
    var hi = x >> 64
    var top = y >> 64
    if hi and top:
        return limit
    var left = UInt128(UInt64(x))
    var right = UInt128(UInt64(y))
    var low = left * right
    if low > limit:
        return limit
    var cross = hi * right + top * left
    if cross > ((limit - low) >> 64):
        return limit
    return low + (cross << 64)


def saturating_multiply[
    d: DType, w: SIMDLength, //
](x: SIMD[d, w], y: SIMD[d, w]) -> SIMD[d, w]:
    """Clamp each product without requiring a 256-bit intermediate."""
    _check[d]()
    var result = SIMD[d, w](0)
    comptime for i in range(Int(w)):
        comptime if d == DType.uint128:
            result[i] = Scalar[d](
                _product[Int(w) == 1](UInt128(x[i]), UInt128(y[i]), UInt128.max)
            )
        else:
            var negative = (x[i] < 0) != (y[i] < 0)
            var limit = UInt128(Int128.max) + UInt128(negative)
            var magnitude = _product[Int(w) == 1](
                _magnitude(Int128(x[i])), _magnitude(Int128(y[i])), limit
            )
            result[i] = Scalar[d](_signed(magnitude, negative))
    return result


def integer_midpoint[
    d: DType, w: SIMDLength, //
](x: SIMD[d, w], y: SIMD[d, w]) -> SIMD[d, w]:
    """Return each exact midpoint, resolving a half unit toward x."""
    _check[d]()
    # Common bits plus half the differing bits give the floor,
    # including for a signed arithmetic right shift.
    var diff = x ^ y
    var floor = (x & y) + (diff >> 1)
    return floor + x.gt(y).select(diff & 1, SIMD[d, w](0))


def _increment(
    rule: DivisionRounding,
    negative: Bool,
    dividend_negative: Bool,
    q: UInt128,
    r: UInt128,
    y: UInt128,
) -> Bool:
    comptime R = DivisionRounding
    if not r or rule == R.toward_zero:
        return False
    if rule == R.away_zero:
        return True
    if rule == R.down:
        return negative
    if rule == R.up:
        return not negative
    if rule == R.euclidean:
        return dividend_negative
    # Compare distances to adjacent multiples without forming 2*r.
    var other = y - r
    if other != r:
        return r > other
    if rule == R.nearest_even:
        return Bool(q & 1)
    if rule == R.nearest_odd:
        return not (q & 1)
    if rule == R.nearest_down:
        return negative
    if rule == R.nearest_up:
        return not negative
    return rule == R.nearest_away


def rounded_div_rem(
    x: Int128, y: Int128, rule: DivisionRounding = DivisionRounding.toward_zero
) raises WideIntegerError -> Tuple[Int128, Int128]:
    """Return q and r with x = q*y+r, honoring the requested quotient rule.

    Reject zero divisors and the unrepresentable signed minimum divided by -1.
    Euclidean division requires a nonnegative remainder.
    """
    if not y:
        raise WideIntegerError.division_by_zero
    if x == Int128.min and y == -1:
        raise WideIntegerError.overflow
    var a = _magnitude(x)
    var b = _magnitude(y)
    var q = a // b
    var r = a % b
    var negative = (x < 0) != (y < 0)
    if _increment(rule, negative, x < 0, q, r, b):
        return _signed(q + 1, negative), _signed(b - r, x >= 0)
    return _signed(q, negative), _signed(r, x < 0)


def rounded_div_rem(
    x: UInt128,
    y: UInt128,
    rule: DivisionRounding = DivisionRounding.toward_zero,
) raises WideIntegerError -> Tuple[UInt128, UnsignedResidual]:
    """Return the unsigned quotient and full signed residual. Reject y=0."""
    if not y:
        raise WideIntegerError.division_by_zero
    var q = x // y
    var r = x % y
    if _increment(rule, False, False, q, r, y):
        return q + 1, UnsignedResidual(True, y - r)
    return q, UnsignedResidual(False, r)


def _full_product(x: UInt128, y: UInt128) -> Tuple[UInt128, UInt128]:
    # Each partial product has two base-2^64 digits. The middle sum
    # fits in 66 bits. Carry it once into the upper word.
    var a = UInt128(UInt64(x))
    var b = x >> 64
    var c = UInt128(UInt64(y))
    var d = y >> 64
    var low = a * c
    var bc = b * c
    var ad = a * d
    var mid = (low >> 64) + UInt128(UInt64(bc)) + UInt128(UInt64(ad))
    var high = b * d + (bc >> 64) + (ad >> 64) + (mid >> 64)
    return high, (mid << 64) | UInt128(UInt64(low))


def _sum_lane[
    d: DType, //
](x: Scalar[d], y: Scalar[d], z: Scalar[d]) -> Tuple[Scalar[d], UInt128]:
    var a = bitcast[.uint128](x)
    var b = bitcast[.uint128](y)
    var high, low = _full_product(a, b)
    var total = low + bitcast[.uint128](z)
    var result = bitcast[d](total)
    var carry = UInt128(total < low)
    comptime if d == DType.int128:
        # Sign-extend both factors to 256 bits. In the high word
        # subtract the opposite factor for each negative input.
        high -= (UInt128(0) - (a >> 127)) & b
        high -= (UInt128(0) - (b >> 127)) & a
        high += carry - (bitcast[.uint128](z) >> 127)
        return result, high + (total >> 127)
    else:
        return result, high | carry


def checked_multiply_add[
    d: DType, w: SIMDLength, //
](x: SIMD[d, w], y: SIMD[d, w], z: SIMD[d, w]) raises WideIntegerError -> SIMD[
    d, w
]:
    """Return exact signed or unsigned x*y+z per lane, allowing cancellation.

    Raise overflow if any final lane is out of range. Inputs are unchanged.
    O(w) time and only the result group plus constant working storage.
    """
    _check[d]()
    var result = SIMD[d, w](0)
    var excess = UInt128(0)
    comptime if Int(w) <= 8:
        comptime for i in range(Int(w)):
            var value, extra = _sum_lane(x[i], y[i], z[i])
            result[i] = value
            excess |= extra
    else:
        for i in range(Int(w)):
            var value, extra = _sum_lane(x[i], y[i], z[i])
            result[i] = value
            excess |= extra
    if excess:
        raise WideIntegerError.overflow
    return result


def _quotient_digit(
    prefix: UInt128, digit: UInt64, divisor: UInt128
) -> Tuple[UInt128, UInt128]:
    # Divide a three-digit value by a normalized two-digit divisor.
    # The leading digit alone overestimates by at most two.
    var top = divisor >> 64
    var q = min(prefix // top, UInt128(UInt64.max))
    var rest = prefix - q * top
    var tail = (rest << 64) | UInt128(digit)
    var cost = q * UInt128(UInt64(divisor))
    var r = tail - cost
    # If rest spills into the third digit, tail had a hidden 2^128
    # and subtraction necessarily leaves a nonnegative remainder.
    if not (rest >> 64) and tail < cost:
        var fixed = r + divisor
        if fixed < r:
            return q - 1, fixed
        return q - 2, fixed + divisor
    return q, r


@inline(.always)
def _product_divide(
    a: UInt128, b: UInt128, d: UInt128
) raises WideIntegerError -> Tuple[UInt128, UInt128]:
    if not d:
        raise WideIntegerError.division_by_zero
    var high, low = _full_product(a, b)
    if high >= d:
        raise WideIntegerError.overflow
    if not high:
        return low // d, low % d
    return _divide_long(high, low, d)


# Keep normalization outside the much smaller single-word division path.
@inline(.never)
def _divide_long(
    var high: UInt128, var low: UInt128, d: UInt128
) -> Tuple[UInt128, UInt128]:
    if (d & (d - 1)) == 0:
        var bits = count_trailing_zeros(d)
        # d=1 is already resolved by the high-word checks.
        return (high << (128 - bits)) | (low >> bits), low & (d - 1)
    if not (d >> 64):
        var first = (high << 64) | (low >> 64)
        var upper = first // d
        var last = ((first % d) << 64) | UInt128(UInt64(low))
        return (upper << 64) | (last // d), last % d

    var shift = UInt128(count_leading_zeros(UInt64(d >> 64)))
    var divisor = d << shift
    if shift:
        high = (high << shift) | (low >> (128 - shift))
        low <<= shift
    var q1, r1 = _quotient_digit(high, UInt64(low >> 64), divisor)
    var q0, r0 = _quotient_digit(r1, UInt64(low), divisor)
    return (q1 << 64) | q0, r0 >> shift


def rounded_product_div_rem(
    x: Int128,
    y: Int128,
    d: Int128,
    rule: DivisionRounding = DivisionRounding.toward_zero,
) raises WideIntegerError -> Tuple[Int128, Int128]:
    """Return rounded q and exact r with x*y = q*d + r and |r| < |d|.

    Reject zero d first, then any rounded quotient outside Int128.
    Products may exceed the word range. Fixed time bound and constant
    space for 128-bit arguments, with no mutation or allocation.
    """
    var divisor = _magnitude(d)
    var q, r = _product_divide(_magnitude(x), _magnitude(y), divisor)
    var product_negative = (x < 0) != (y < 0)
    var negative = product_negative != (d < 0)
    var increment = _increment(rule, negative, product_negative, q, r, divisor)
    if q > UInt128(Int128.max) + UInt128(negative) - UInt128(increment):
        raise WideIntegerError.overflow
    if increment:
        return _signed(q + 1, negative), _signed(
            divisor - r, not product_negative
        )
    return _signed(q, negative), _signed(r, product_negative)


def rounded_product_div_rem(
    x: UInt128,
    y: UInt128,
    d: UInt128,
    rule: DivisionRounding = DivisionRounding.toward_zero,
) raises WideIntegerError -> Tuple[UInt128, UnsignedResidual]:
    """Return rounded q and signed residual r with x*y = q*d + r and |r| < d.

    Zero d raises division_by_zero before checking the quotient for overflow.
    Fixed time bound and constant space. No mutation or allocation.
    """
    var q, r = _product_divide(x, y, d)
    if _increment(rule, False, False, q, r, d):
        if q == UInt128.max:
            raise WideIntegerError.overflow
        return q + 1, UnsignedResidual(True, d - r)
    return q, UnsignedResidual(False, r)
