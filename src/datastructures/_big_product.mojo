"""Magnitude products: schoolbook, Karatsuba and one modular transform.

Work on little-endian base-2^64 limbs. Every tier computes the exact integer
product, so the cutoffs below only affect speed.
"""

from std.bit import bit_width
from std.collections import ImmSpan, MutSpan, Span
from ._big_words import _pair_words, _trim, _unpair_words
from ._modular_transform import (
    _MAX_TRANSFORM,
    _ModularTransform,
    _mod_multiply,
)

# Limbs in the shorter operand where each tier overtakes the previous one.
comptime _KARATSUBA_LIMBS = 32
comptime _SQUARE_KARATSUBA_LIMBS = 48
comptime _TRANSFORM_LIMBS = 5120

# A limb splits into this many 16-bit transform digits.
comptime _DIGITS = 4


def _schoolbook(
    z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], y: ImmSpan[UInt64, _]
):
    # Requires len(z) == len(x) + len(y). With B=2^64,
    # (B-1)^2 + (B-1) + (B-1) = B^2-1 fits the double-width carry.
    z.fill(0)
    for i in range(len(x)):
        var digit = UInt128(x[i])
        if digit == 0:
            continue
        var carry = UInt128(0)
        for j in range(len(y)):
            carry += digit * UInt128(y.unsafe_get(j)) + UInt128(
                z.unsafe_get(i + j)
            )
            z.unsafe_get(i + j) = UInt64(carry)
            carry >>= 64
        z[i + len(y)] = UInt64(carry)


def _schoolbook_square(z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _]):
    # Accumulate each cross product once, then double and add the squares.
    var n = len(x)
    z.fill(0)
    for i in range(n):
        var digit = UInt128(x[i])
        var carry = UInt128(0)
        for j in range(i + 1, n):
            carry += digit * UInt128(x.unsafe_get(j)) + UInt128(
                z.unsafe_get(i + j)
            )
            z.unsafe_get(i + j) = UInt64(carry)
            carry >>= 64
        z[i + n] = UInt64(carry)
    var carry = UInt128(0)
    var shifted = UInt64(0)
    for i in range(n):
        var square = UInt128(x[i]) * UInt128(x[i])
        var low = z[2 * i]
        var high = z[2 * i + 1]
        carry += UInt128((low << 1) | shifted) + UInt128(UInt64(square))
        z[2 * i] = UInt64(carry)
        carry >>= 64
        carry += UInt128((high << 1) | (low >> 63)) + (square >> 64)
        z[2 * i + 1] = UInt64(carry)
        carry >>= 64
        shifted = high >> 63


def _add_at(z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], start: Int):
    # The caller guarantees that the sum fits z.
    var carry = UInt128(0)
    for i in range(len(x)):
        carry += UInt128(z[start + i]) + UInt128(x[i])
        z[start + i] = UInt64(carry)
        carry >>= 64
    var i = start + len(x)
    while carry:
        carry += UInt128(z[i])
        z[i] = UInt64(carry)
        carry >>= 64
        i += 1


def _append_distance(
    mut result: List[UInt64], low: ImmSpan[UInt64, _], high: ImmSpan[UInt64, _]
) -> Bool:
    # Append |low - high| over len(low) >= len(high) limbs. True if negative.
    var start = len(result)
    var borrow = UInt64(0)
    for i in range(len(low)):
        var a = low[i]
        var b = high[i] if i < len(high) else UInt64(0)
        var difference = a - b
        result.append(difference - borrow)
        borrow = UInt64(a < b) | UInt64(difference < borrow)
    if not borrow:
        return False
    # Negate the two's complement pattern.
    var carry = True
    for i in range(start, len(result)):
        result[i] = ~result[i] + UInt64(carry)
        carry = carry and result[i] == 0
    return True


def _karatsuba[
    square: Bool
](z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], y: ImmSpan[UInt64, _]):
    # Equal lengths n >= 2. x = x1 B^h + x0 and likewise y. Then
    # x0 y1 + x1 y0 = x0 y0 + x1 y1 - (x0-x1)(y0-y1).
    var n = len(x)
    var h = (n + 1) // 2
    _multiply_limbs[square](z[: 2 * h], x[:h], y[:h])
    _multiply_limbs[square](z[2 * h :], x[h:], y[h:])
    var distances = List[UInt64](capacity=2 * h)
    var negative = _append_distance(distances, x[:h], x[h:])
    var middle = List[UInt64](length=2 * h, fill=0)
    comptime if square:
        negative = False
        _multiply_limbs[True](
            Span(middle), Span(distances).as_imm(), Span(distances).as_imm()
        )
    else:
        negative = _append_distance(distances, y[:h], y[h:]) != negative
        _multiply_limbs[False](
            Span(middle), distances[:h].as_imm(), distances[h:].as_imm()
        )
    # The signed carry stays in [-1, 2] and is nonnegative at the end.
    var carry = Int128(0)
    for i in range(2 * h):
        carry += Int128(z[i])
        if 2 * h + i < 2 * n:
            carry += Int128(z[2 * h + i])
        if negative:
            carry += Int128(middle[i])
        else:
            carry -= Int128(middle[i])
        middle[i] = UInt64(carry)
        carry >>= 64
    _add_at(z, Span(middle).as_imm(), h)
    if carry:
        var top: List[UInt64] = [UInt64(carry)]
        _add_at(z, Span(top).as_imm(), 3 * h)


def _multiply_blocks(
    z: MutSpan[UInt64, _],
    x: ImmSpan[UInt64, _],
    y: ImmSpan[UInt64, _],
    width: Int,
):
    # Split the longer operand. Each partial sum is below B^(end+len(x)).
    z.fill(0)
    var part = List[UInt64](length=len(x) + width, fill=0)
    for start in range(0, len(y), width):
        var block = y[start : min(start + width, len(y))]
        var size = len(x) + len(block)
        if len(x) <= len(block):
            _multiply_limbs[False](part[:size], x, block)
        else:
            _multiply_limbs[False](part[:size], block, x)
        _add_at(z, part[:size].as_imm(), start)


def _multiply_limbs[
    square: Bool
](z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], y: ImmSpan[UInt64, _]):
    # Overwrite z with x*y. Requires len(x) <= len(y) and
    # len(z) == len(x) + len(y). If square is set then x and y are equal.
    # Every recursion at least halves a length in O(1) levels.
    var m = len(x)
    var n = len(y)
    comptime cutoff = _SQUARE_KARATSUBA_LIMBS if square else _KARATSUBA_LIMBS
    if m < cutoff:
        comptime if square:
            _schoolbook_square(z, x)
        else:
            _schoolbook(z, x, y)
    elif m >= _TRANSFORM_LIMBS and n > 4 * m:
        _multiply_blocks(z, x, y, 3 * m)
    elif m >= _TRANSFORM_LIMBS and m + n <= _MAX_TRANSFORM // _DIGITS:
        _transform_product[square](z, x, y)
    elif m == n:
        _karatsuba[square](z, x, y)
    else:
        _multiply_blocks(z, x, y, m)


def _spread(x: ImmSpan[UInt64, _], size: Int) -> List[UInt64]:
    var digits = List[UInt64](length=size, fill=0)
    for i in range(len(x)):
        for k in range(_DIGITS):
            digits[_DIGITS * i + k] = (x[i] >> UInt64(16 * k)) & 0xFFFF
    return digits^


def _transform_product[
    square: Bool
](z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], y: ImmSpan[UInt64, _]):
    # Convolve 16-bit digits. All 4(m+n) of them fit the transform, so the
    # cyclic product does not wrap. The shorter operand has at most 2^31, so
    # a coefficient is at most 2^31 (2^16-1)^2 < 2^63 < p and is exact.
    var transform = _ModularTransform(_DIGITS * (len(x) + len(y)))
    var a = _spread(x, transform.size)
    transform.forward(a)
    comptime if square:
        for i in range(transform.size):
            a[i] = _mod_multiply(a[i], a[i])
    else:
        var b = _spread(y, transform.size)
        transform.forward(b)
        for i in range(transform.size):
            a[i] = _mod_multiply(a[i], b[i])
    transform.inverse(a)
    # carry < 2^48 always, thus coefficient + carry < 2^64.
    var carry = UInt64(0)
    for i in range(len(z)):
        var limb = UInt64(0)
        for k in range(_DIGITS):
            carry += a[_DIGITS * i + k]
            limb |= (carry & 0xFFFF) << UInt64(16 * k)
            carry >>= 16
        z[i] = limb


def _product_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    """Multiply trimmed magnitudes in either order.

    For m <= n words use O(mn) time below the cutoffs, then
    O(n m^0.585) and finally O(n log m) while products fit the transform,
    at most 2^31 words. Larger ones split by Karatsuba down to it.
    Storage is O(m+n). An operand passed twice is squared.
    """
    if not a or not b:
        return List[UInt32]()
    if min(len(a), len(b)) < 12:
        return _short_product(a, b) if len(a) <= len(b) else _short_product(
            b, a
        )
    var x = _pair_words(a)
    var z: List[UInt64]
    if len(a) == len(b) and a.unsafe_ptr() == b.unsafe_ptr():
        z = List[UInt64](length=2 * len(x), fill=0)
        _multiply_limbs[True](Span(z), Span(x).as_imm(), Span(x).as_imm())
    else:
        var y = _pair_words(b)
        z = List[UInt64](length=len(x) + len(y), fill=0)
        if len(x) <= len(y):
            _multiply_limbs[False](Span(z), Span(x).as_imm(), Span(y).as_imm())
        else:
            _multiply_limbs[False](Span(z), Span(y).as_imm(), Span(x).as_imm())
    return _unpair_words(z)


def _short_product(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    # The outer loop runs over the shorter argument.
    var result = List[UInt32](length=len(a) + len(b), fill=0)
    for i in range(len(a)):
        var coefficient = UInt64(a[i])
        if coefficient == 0:
            continue
        var carry = UInt64(0)
        # With B=2^32, (B-1)^2 + (B-1) + (B-1) = UInt64.max.
        for j in range(len(b)):
            carry += coefficient * UInt64(b[j]) + UInt64(result[i + j])
            result[i + j] = UInt32(carry)
            carry >>= 32
        result[i + len(b)] = UInt32(carry)
    _trim(result)
    return result^


def _power_words(base: List[UInt32], exponent: Int) -> List[UInt32]:
    """Raise a trimmed magnitude to exponent >= 0 from its highest bit.

    The last square dominates, so the cost is that of a constant number
    of products near the output size. Zero to the zero is one.
    """
    if not exponent:
        return [UInt32(1)]
    var result = base.copy()
    for bit in range(bit_width(exponent) - 2, -1, -1):
        result = _product_words(result, result)
        if (exponent >> bit) & 1:
            result = _product_words(result, base)
    return result^
