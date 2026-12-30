"""Exact shifts, sign extension and recursive base-2^32 division."""
from std.bit import count_leading_zeros
from std.collections import ImmSpan, Span
from ._big_product import _product_words
from ._big_words import (
    _compare_words,
    _difference_words,
    _divide_word,
    _sum_words,
    _trim,
)

# Shorter of the divisor and quotient, in words, where recursion pays off.
comptime _RECURSIVE_WORDS = 160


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


def _divide_schoolbook(
    a: List[UInt32], b: List[UInt32]
) -> Tuple[List[UInt32], List[UInt32]]:
    # Knuth D. Requires trimmed a >= b > 0.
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


def _slice_words(a: List[UInt32], start: Int, end: Int) -> List[UInt32]:
    # Copy the digits in [start, end) that exist, without high zeros.
    var result = List[UInt32]()
    if start < len(a):
        result.extend(a[start : min(end, len(a))])
        _trim(result)
    return result^


def _join_words(
    low: ImmSpan[UInt32, _], high: List[UInt32], width: Int
) -> List[UInt32]:
    # low + B^width high for len(low) <= width.
    var result = List[UInt32](capacity=width + len(high))
    result.extend(low)
    if high:
        for _ in range(len(low), width):
            result.append(0)
        result.extend(Span(high))
    _trim(result)
    return result^


def _add_words(a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    return _sum_words(a, b) if len(a) >= len(b) else _sum_words(b, a)


def _correct_quotient(
    a: List[UInt32],
    b: List[UInt32],
    split: Int,
    var q: List[UInt32],
    r: List[UInt32],
) -> Tuple[List[UInt32], List[UInt32]]:
    # q and r divide the digits of a from split up by those of b, where the
    # latter's top bit is set and q < B^(len(b)-split). Dropping the low
    # digits of b can only raise the quotient, by at most two.
    var low = _slice_words(b, 0, split)
    var excess = _product_words(q, low) if len(q) <= len(
        low
    ) else _product_words(low, q)
    var rest = _join_words(a[: min(split, len(a))], r, split)
    while _compare_words(rest, excess) < 0:
        q = _difference_words(q, [UInt32(1)])
        rest = _add_words(rest, b)
    return q^, _difference_words(rest, excess)


def _divide_step(
    a: List[UInt32], b: List[UInt32], high: List[UInt32], h: Int
) -> Tuple[List[UInt32], List[UInt32]]:
    # Three half blocks by two: a < B^h b, len(b) = 2h, high = b // B^h.
    var top = _slice_words(a, h, len(a))
    if _compare_words(_slice_words(a, 2 * h, len(a)), high) < 0:
        var q, r = _divide_block(top, high, h)
        return _correct_quotient(a, b, h, q^, r)
    # The leading halves agree. Use q = B^h - 1 with
    # remainder top - q * high = top - B^h high + high.
    var q = List[UInt32](length=h, fill=UInt32.max)
    var r = _add_words(
        _difference_words(top, _join_words(Span(q)[:0], high, h)), high
    )
    return _correct_quotient(a, b, h, q^, r)


def _divide_block(
    a: List[UInt32], b: List[UInt32], n: Int
) -> Tuple[List[UInt32], List[UInt32]]:
    # Burnikel and Ziegler's two blocks by one. Requires len(b) = n with
    # its top bit set and a < B^n b. Each level halves n.
    if _compare_words(a, b) < 0:
        return List[UInt32](), a.copy()
    if n % 2 or n < _RECURSIVE_WORDS:
        return _divide_schoolbook(a, b)
    var h = n // 2
    var high = _slice_words(b, h, n)
    var q1, r1 = _divide_step(_slice_words(a, h, len(a)), b, high, h)
    var q0, r0 = _divide_step(
        _join_words(a[: min(h, len(a))], r1, h), b, high, h
    )
    return _join_words(Span(q0), q1, h), r0^


def _divide_long(
    a: List[UInt32], b: List[UInt32]
) -> Tuple[List[UInt32], List[UInt32]]:
    # Pad b to n = m 2^k digits with m below the cutoff, then divide
    # one n-digit block of a at a time from the top.
    var m = len(b)
    var scale = 1
    while m >= _RECURSIVE_WORDS:
        m = (m + 1) // 2
        scale *= 2
    var n = m * scale
    var shift = 32 * (n - len(b)) + Int(count_leading_zeros(b[len(b) - 1]))
    var u = _left_words(a, shift)
    var v = _left_words(b, shift)
    var start = (len(u) - 1) // n * n
    var quotient = List[UInt32](length=start + n, fill=0)
    var rest = List[UInt32]()
    while start >= 0:
        # rest < v, so the joined value is below B^n v.
        var q, r = _divide_block(
            _join_words(u[start : min(start + n, len(u))], rest, n), v, n
        )
        for i in range(len(q)):
            quotient[start + i] = q[i]
        rest = r^
        start -= n
    _trim(quotient)
    return quotient^, _right_words(rest, shift, False)


def _divide_words(
    a: List[UInt32], b: List[UInt32]
) -> Tuple[List[UInt32], List[UInt32]]:
    """Divide trimmed a by trimmed b > 0. Return trimmed quotient and remainder.

    For n divisor and k quotient words take O(1+nk) time below the cutoff.
    With s=min(n,k) and M the product time, larger inputs take
    O(max(n,k)/s M(s) log s). Storage and copies are O(len(a)+n).
    """
    if _compare_words(a, b) < 0:
        return List[UInt32](), a.copy()
    var n = len(b)
    var k = len(a) - n + 1
    if min(n, k) < _RECURSIVE_WORDS:
        return _divide_schoolbook(a, b)
    if k >= n:
        return _divide_long(a, b)
    # A short quotient depends on the top 2k digits, up to two units.
    var shift = Int(count_leading_zeros(b[n - 1]))
    var u = _left_words(a, shift)
    var v = _left_words(b, shift)
    var split = n - k
    var q, r = _divide_long(
        _slice_words(u, split, len(u)), _slice_words(v, split, n)
    )
    var quotient, rest = _correct_quotient(u, v, split, q^, r)
    return quotient^, _right_words(rest, shift, False)
