"""Magnitude products: schoolbook, Karatsuba and one modular transform.

Work on little-endian base-2^64 limbs. Every tier computes the exact integer
product, so the cutoffs below only affect speed.
"""

from std.bit import bit_width
from std.collections import ImmSpan, MutSpan, Span
from ._big_words import _pair_words, _trim, _unpair_words

# Limbs in the shorter operand where each tier overtakes the previous one.
comptime _KARATSUBA_LIMBS = 32
comptime _SQUARE_KARATSUBA_LIMBS = 48
comptime _TRANSFORM_LIMBS = 3072

# The transform works modulo p = 2^64 - 2^32 + 1. Its multiplicative group
# has order 2^32 (2^32 - 1) and generator 7, which bounds the length.
comptime _PRIME = UInt64(0xFFFFFFFF00000001)
comptime _FOLD = UInt64(0xFFFFFFFF)
comptime _TRANSFORM_LOG = 32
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
    elif m >= _TRANSFORM_LIMBS and m + n <= (1 << _TRANSFORM_LOG) // _DIGITS:
        _transform_product[square](z, x, y)
    elif m == n:
        _karatsuba[square](z, x, y)
    else:
        _multiply_blocks(z, x, y, m)


@inline(.always)
def _mod_add(a: UInt64, b: UInt64) -> UInt64:
    var gap = _PRIME - b
    return a - gap if a >= gap else a + b


@inline(.always)
def _mod_subtract(a: UInt64, b: UInt64) -> UInt64:
    return a - b if a >= b else a + (_PRIME - b)


@inline(.always)
def _mod_multiply(a: UInt64, b: UInt64) -> UInt64:
    # Write the product as low + 2^64 mid + 2^96 high with 32-bit mid, high.
    # Modulo p, 2^64 = 2^32 - 1 and 2^96 = -1.
    var product = UInt128(a) * UInt128(b)
    var low = UInt64(product)
    var top = UInt64(product >> 64)
    var high = top >> 32
    var difference = low - high
    if low < high:
        # Wrapping added 2^64. The result stays nonnegative since
        # the wrapped difference is at least 2^64 - 2^32 + 1.
        difference -= _FOLD
    var fold = (top & _FOLD) * _FOLD
    var result = difference + fold
    if result < fold:
        # The wrapped sum is below 2^64 - 2^32, so this cannot wrap.
        result += _FOLD
    return result - _PRIME if result >= _PRIME else result


def _mod_power(base: UInt64, var exponent: UInt64) -> UInt64:
    var result = UInt64(1)
    var factor = base
    while exponent:
        if exponent & 1:
            result = _mod_multiply(result, factor)
        factor = _mod_multiply(factor, factor)
        exponent >>= 1
    return result


def _twiddles(size: Int) -> List[UInt64]:
    # Entry h+j holds w^j for the root w of order 2h, for each power h < size.
    var table = List[UInt64](length=size, fill=1)
    var h = size // 2
    var root = _mod_power(7, (_PRIME - 1) // UInt64(size))
    for j in range(1, h):
        table[h + j] = _mod_multiply(table[h + j - 1], root)
    for i in range(h - 1, 0, -1):
        table[i] = table[2 * i]
    return table^


def _forward(mut a: List[UInt64], start: Int, size: Int, table: List[UInt64]):
    # Decimation in frequency: natural order in, bit-reversed order out.
    # Finish each half before the other to stay in cache.
    if size < 2:
        return
    var h = size // 2
    var values = Span(a)[start : start + size]
    var roots = Span(table)[h:size]
    for j in range(h):
        var u = values.unsafe_get(j)
        var v = values.unsafe_get(j + h)
        values.unsafe_get(j) = _mod_add(u, v)
        values.unsafe_get(j + h) = _mod_multiply(
            _mod_subtract(u, v), roots.unsafe_get(j)
        )
    _forward(a, start, h, table)
    _forward(a, start + h, h, table)


def _inverse(mut a: List[UInt64], start: Int, size: Int, table: List[UInt64]):
    # Decimation in time from bit-reversed order, without the 1/size factor.
    if size < 2:
        return
    var h = size // 2
    _inverse(a, start, h, table)
    _inverse(a, start + h, h, table)
    var values = Span(a)[start : start + size]
    var roots = Span(table)[h:size]
    var u0 = values[0]
    var v0 = values[h]
    values[0] = _mod_add(u0, v0)
    values[h] = _mod_subtract(u0, v0)
    for j in range(1, h):
        # w^(-j) = -w^(h-j) since w^h = -1.
        var u = values.unsafe_get(j)
        var v = _mod_multiply(values.unsafe_get(j + h), roots.unsafe_get(h - j))
        values.unsafe_get(j) = _mod_subtract(u, v)
        values.unsafe_get(j + h) = _mod_add(u, v)


def _forward_thirds(mut a: List[UInt64], root: UInt64):
    # One radix-3 layer of a transform whose root has order len(a) = 3h.
    var h = len(a) // 3
    var cube = _mod_power(root, UInt64(h))
    var w = UInt64(1)
    for j in range(h):
        var x = a[j]
        var y = a[j + h]
        var z = a[j + 2 * h]
        # With 1 + cube + cube^2 = 0, x + c^2 y + c z = x - y - c(y - z).
        var turn = _mod_multiply(_mod_subtract(y, z), cube)
        a[j] = _mod_add(_mod_add(x, y), z)
        a[j + h] = _mod_multiply(_mod_add(_mod_subtract(x, z), turn), w)
        a[j + 2 * h] = _mod_multiply(
            _mod_subtract(_mod_subtract(x, y), turn), _mod_multiply(w, w)
        )
        w = _mod_multiply(w, root)


def _inverse_thirds(mut a: List[UInt64], root: UInt64):
    var h = len(a) // 3
    var cube = _mod_power(root, UInt64(h))
    var back = _mod_power(root, _PRIME - 2)
    var w = UInt64(1)
    for j in range(h):
        var x = a[j]
        var y = _mod_multiply(a[j + h], w)
        var z = _mod_multiply(a[j + 2 * h], _mod_multiply(w, w))
        var turn = _mod_multiply(_mod_subtract(y, z), cube)
        a[j] = _mod_add(_mod_add(x, y), z)
        a[j + h] = _mod_subtract(_mod_subtract(x, y), turn)
        a[j + 2 * h] = _mod_add(_mod_subtract(x, z), turn)
        w = _mod_multiply(w, back)


def _transform_size(digits: Int) -> Int:
    # Smallest 2^k or 3 * 2^k at least digits, to halve the padding steps.
    var size = 1
    while size < digits:
        size *= 2
    return 3 * (size // 4) if 3 * (size // 4) >= digits else size


def _spread(x: ImmSpan[UInt64, _], size: Int) -> List[UInt64]:
    var digits = List[UInt64](length=size, fill=0)
    for i in range(len(x)):
        for k in range(_DIGITS):
            digits[_DIGITS * i + k] = (x[i] >> UInt64(16 * k)) & 0xFFFF
    return digits^


def _transform_product[
    square: Bool
](z: MutSpan[UInt64, _], x: ImmSpan[UInt64, _], y: ImmSpan[UInt64, _]):
    # Convolve 16-bit digits. The size N <= 2^32 divides p-1 and holds all
    # 4(m+n) digits, so the cyclic product does not wrap. The shorter
    # operand has at most N/2 <= 2^31 digits, so a coefficient is at most
    # 2^31 (2^16-1)^2 < 2^63 < p and is recovered exactly.
    var size = _transform_size(_DIGITS * (len(x) + len(y)))
    var part = size // 3 if size % 3 == 0 else size
    var root = _mod_power(7, (_PRIME - 1) // UInt64(size))
    var table = _twiddles(part)

    def forward(mut values: List[UInt64]) {imm}:
        if part != size:
            _forward_thirds(values, root)
        for start in range(0, size, part):
            _forward(values, start, part, table)

    var a = _spread(x, size)
    forward(a)
    comptime if square:
        for i in range(size):
            a[i] = _mod_multiply(a[i], a[i])
    else:
        var b = _spread(y, size)
        forward(b)
        for i in range(size):
            a[i] = _mod_multiply(a[i], b[i])
    for start in range(0, size, part):
        _inverse(a, start, part, table)
    if part != size:
        _inverse_thirds(a, root)
    # 1/N modulo p. N divides p-1, so -(p-1)/N * N = 1.
    var scale = _PRIME - (_PRIME - 1) // UInt64(size)
    # carry < 2^48 always, thus coefficient + carry < 2^64.
    var carry = UInt64(0)
    for i in range(len(z)):
        var limb = UInt64(0)
        for k in range(_DIGITS):
            carry += _mod_multiply(a[_DIGITS * i + k], scale)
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
