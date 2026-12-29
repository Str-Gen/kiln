"""Exact integer counts with result bit limits and word-sized product leaves."""

from std.bit import count_leading_zeros
from std.math import factorial
from std.sys import size_of
from .big_integer import BigInt


comptime _DEFAULT_BITS = 1 << 20


enum CountingError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid bit budget, index or an exact result too large for the budget."""

    case invalid_budget
    case negative_index
    case output_limit


def _budget(max_bits: Int) raises CountingError:
    if max_bits < 0:
        raise CountingError.invalid_budget


def _fits(bits: Int, max_bits: Int) raises CountingError:
    if bits > max_bits:
        raise CountingError.output_limit


def _word_result(x: UInt64, max_bits: Int) raises CountingError -> BigInt:
    _fits(64 - Int(count_leading_zeros(x)), max_bits)
    return BigInt.from_unsigned(x)


def _tree[
    step: Int
](first: UInt64, count: Int, max_bits: Int) raises CountingError -> BigInt:
    # All factors are positive and fit UInt64. Pack a whole subtree
    # when even count copies of the largest bit width fit one word.
    var last = first + UInt64(count - 1) * UInt64(step)
    var width = 64 - Int(count_leading_zeros(last))
    if count <= 64 // width:
        var product = UInt64(1)
        for i in range(count):
            product *= first + UInt64(i) * UInt64(step)
        return _word_result(product, max_bits)
    var middle = count // 2
    var right = first + UInt64(middle) * UInt64(step)
    var a = _tree[step](first, middle, max_bits)
    var b = _tree[step](right, count - middle, max_bits)
    # Product bit length is the sum of lengths or one less.
    _fits(a.bit_length() - 1, max_bits - b.bit_length())
    var result = a * b
    _fits(result.bit_length(), max_bits)
    return result^


def _progression[
    step: Int
](first: UInt64, count: Int, max_bits: Int) raises CountingError -> BigInt:
    comptime assert step in (1, 2)
    if not count:
        return _word_result(1, max_bits)
    # At most one factor can equal one. Charge a stronger lower
    # bound for the upper half before visiting any product leaves.
    _fits(count, max_bits)
    var mid = count // 2
    var high = first + UInt64(mid) * UInt64(step)
    var log_floor = 63 - Int(count_leading_zeros(high))
    if Int128(count - mid) * Int128(log_floor) >= Int128(max_bits):
        raise CountingError.output_limit
    return _tree[step](first, count, max_bits)


def big_factorial(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return n! as an owned BigInt with 0! = 1.

    Reject a negative budget, negative n or a result above max_bits.
    For W result words use O(1+n+W^2) time and O(W+log(n+2)) space.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    if n <= (12 if size_of[Int]() == 4 else 20):
        return _word_result(UInt64(factorial(n)), max_bits)
    return _progression[1](1, n, max_bits)


def double_factorial(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return n!! = n(n-2)... as an owned BigInt with 0!! = 1!! = 1.

    Reject a negative budget, negative n or a result above max_bits.
    For W result words use O(1+n+W^2) time and O(W+log(n+2)) space.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    return _progression[2](UInt64(2 - n % 2), n // 2 + n % 2, max_bits)
