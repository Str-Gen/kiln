"""Exact shifts, sign extension and normalized base-2^32 division."""
from std.bit import count_leading_zeros
from ._big_words import _trim, _compare_words, _divide_word


def _left_words(a: List[UInt32], count: Int) -> List[UInt32]:
    if not a:
        return List[UInt32]()
    var offset = count // 32
    var shift = UInt64(count % 32)
    var words = List[UInt32](length=offset + len(a) + 1, fill=0)
    var carry = UInt64(0)
    for i in range(len(a)):
        carry |= UInt64(a[i]) << shift
        words[offset + i] = UInt32(carry)
        carry >>= 32
    words[offset + len(a)] = UInt32(carry)
    _trim(words)
    return words^


def _right_words(a: List[UInt32], count: Int, round_up: Bool) -> List[UInt32]:
    var offset = count // 32
    if offset >= len(a):
        if round_up and a:
            return [UInt32(1)]
        return List[UInt32]()
    var shift = UInt32(count % 32)
    var words = List[UInt32](length=len(a) - offset, fill=0)
    if shift == 0:
        for i in range(len(words)):
            words[i] = a[offset + i]
    else:
        for i in range(len(words) - 1):
            words[i] = (a[offset + i] >> shift) | (
                a[offset + i + 1] << (32 - shift)
            )
        words[len(words) - 1] = a[len(a) - 1] >> shift
    if round_up:
        # A negative integer with any discarded bits rounds down,
        # so increase its remaining magnitude by one.
        var discarded = (a[offset] & ((UInt32(1) << shift) - 1)) != 0
        if not discarded:
            for i in range(offset):
                if a[i]:
                    discarded = True
                    break
        if discarded:
            var i = 0
            while i < len(words) and words[i] == UInt32.max:
                words[i] = 0
                i += 1
            if i == len(words):
                words.append(1)
            else:
                words[i] += 1
    _trim(words)
    return words^


def _negate_pattern(mut words: List[UInt32]):
    # Complementing plus one preserves the low zero words. The
    # first nonzero word absorbs the carry. The rest are independent.
    var i = 0
    while i < len(words) and words[i] == 0:
        i += 1
    if i < len(words):
        words[i] = UInt32(0) - words[i]
        for j in range(i + 1, len(words)):
            words[j] = ~words[j]


def _combine_pattern[op: Int](mut x: List[UInt32], y: List[UInt32]):
    for i in range(len(y)):
        comptime if op == 0:
            x[i] &= y[i]
        elif op == 1:
            x[i] |= y[i]
        else:
            x[i] ^= y[i]


def _binary_words[
    op: Int
](
    a: List[UInt32], a_negative: Bool, b: List[UInt32], b_negative: Bool
) -> Tuple[List[UInt32], Bool]:
    # Leave one full sign word. This also handles a negative result
    # whose absolute value is a power just beyond the input width.
    var n = max(len(a), len(b)) + 1
    var x = List[UInt32](length=n, fill=0)
    for i in range(len(a)):
        x[i] = a[i]
    if a_negative:
        _negate_pattern(x)
    if b_negative:
        var y = List[UInt32](length=n, fill=0)
        for i in range(len(b)):
            y[i] = b[i]
        _negate_pattern(y)
        _combine_pattern[op](x, y)
    else:
        _combine_pattern[op](x, b)
        comptime if op == 0:
            for i in range(len(b), n):
                x[i] = 0
    var negative = x[n - 1] != 0
    if negative:
        _negate_pattern(x)
    _trim(x)
    return x^, negative


def _estimate(u: List[UInt32], k: Int, v: List[UInt32]) -> UInt64:
    # v has at least two words and its top bit is set. The high
    # word of u's window is at most the high word of v.
    var n = len(v)
    var hi = UInt64(v[n - 1])
    var top = UInt64(u[k + n])
    var next_word = UInt64(u[k + n - 1])
    var base = UInt64(1) << 32
    var q = base - 1
    var r = next_word + hi
    if top < hi:
        var pair = (top << 32) | next_word
        q = pair // hi
        r = pair % hi
    # Check another digit before performing the full subtraction.
    # An r >= base makes the right side at least base squared.
    while r < base and q * UInt64(v[n - 2]) > (
        (r << 32) | UInt64(u[k + n - 2])
    ):
        q -= 1
        r += hi
    return q


def _subtract_multiple(
    mut u: List[UInt32], k: Int, v: List[UInt32], q: UInt64
) -> Bool:
    var carry = UInt64(0)
    for i in range(len(v)):
        var product = q * UInt64(v[i]) + carry
        var digit = UInt64(u[k + i]) - UInt64(UInt32(product))
        u[k + i] = UInt32(digit)
        carry = (product >> 32) + (digit >> 63)
    var top = UInt64(u[k + len(v)]) - carry
    u[k + len(v)] = UInt32(top)
    return (top >> 63) != 0


def _restore(mut u: List[UInt32], k: Int, v: List[UInt32]):
    var carry = UInt64(0)
    for i in range(len(v)):
        carry += UInt64(u[k + i]) + UInt64(v[i])
        u[k + i] = UInt32(carry)
        carry >>= 32
    u[k + len(v)] += UInt32(carry)


def _divide_words(
    a: List[UInt32], b: List[UInt32]
) -> Tuple[List[UInt32], List[UInt32]]:
    # Requires b > 0. Keep inputs unmodified and return reduced digits.
    if _compare_words(a, b) < 0:
        return List[UInt32](), a.copy()
    if len(b) == 1:
        var q = a.copy()
        var r = _divide_word(q, b[0])
        var tail = List[UInt32]()
        if r:
            tail.append(r)
        return q^, tail^
    var n = len(b)
    var shift = Int(count_leading_zeros(b[n - 1]))
    var u = _left_words(a, shift)
    var v = _left_words(b, shift)
    if len(u) == len(a):
        u.append(0)
    var quotient = List[UInt32](length=len(a) - n + 1, fill=0)
    for k in range(len(a) - n, -1, -1):
        # Skip a zero digit without walking the entire divisor.
        if u[k + n] == 0 and u[k + n - 1] < v[n - 1]:
            continue
        var guess = _estimate(u, k, v)
        if guess and _subtract_multiple(u, k, v, guess):
            # The top-digit test can leave the estimate one too high.
            guess -= 1
            _restore(u, k, v)
        quotient[k] = UInt32(guess)
    _trim(quotient)
    _trim(u)
    return quotient^, _right_words(u, shift, False)
