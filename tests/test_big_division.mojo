from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import BigInt, BigIntError
from datastructures._big_gcd import (
    _HALF_GCD_WORDS,
    _gcd_words,
    _half_gcd,
)
from datastructures._big_division import (
    _RECURSIVE_WORDS,
    _divide_long,
    _divide_schoolbook,
    _divide_words,
)


def check(a: BigInt, b: BigInt) raises:
    var q, r = a.div_rem(b)
    assert_equal(q * b + r, a)
    assert_true(r.magnitude() < b.magnitude())
    assert_true(not r or r.sign() == a.sign())
    var f, t = a.floor_div_rem(b)
    assert_equal(f * b + t, a)
    assert_true(t.magnitude() < b.magnitude())
    assert_true(not t or t.sign() == b.sign())
    assert_equal(a // b, f)
    assert_equal(a % b, t)


def test_native_sign_cases() raises:
    for x in range(-95, 96):
        for d in range(-24, 25):
            if d == 0:
                continue
            var a = BigInt(x)
            var b = BigInt(d)
            var q, r = a.div_rem(b)
            var n = abs(x) // abs(d)
            if (x < 0) != (d < 0):
                n = -n
            assert_equal(q.to_int(), n)
            assert_equal(r.to_int(), x - n * d)
            assert_equal((a // b).to_int(), x // d)
            assert_equal((a % b).to_int(), x % d)
    var a = BigInt(Int.min)
    assert_equal(a // BigInt(-1), -a)
    with assert_raises[BigIntError]():
        _ = a.div_rem(BigInt())
    with assert_raises[BigIntError]():
        _ = BigInt() // BigInt()
    with assert_raises[BigIntError]():
        _ = a % BigInt()
    assert_equal(a.to_int(), Int.min)


def test_quotient_estimate_and_add_back() raises:
    var one = BigInt(1)
    # A leading estimate of one with a matching prefix and smaller
    # low digit must add the divisor back after trial subtraction.
    var radix = BigInt.from_unsigned(4294967296)
    for hex in [
        "100000001",
        "80000000ffffffff",
        "ffffffffffffffff",
        "800000000000000000000001",
        "80000000ffffffffffffffff",
        "ffffffff0000000100000001",
        "10000000000000001",
    ]:
        var b = BigInt.parse(hex, 16)
        var a = b * radix + b - one
        var q, r = a.div_rem(b)
        assert_equal(q, radix)
        assert_equal(r, b - one)
        for k in [one.copy(), radix - one, radix + one, radix * radix - one]:
            var n = b * k + one
            check(n, b)
            check(-n, b)
            check(n, -b)
            check(-n, -b)
            assert_equal(n // b, k)
            assert_equal(b // n, BigInt())


def test_large_quotient_reconstruction() raises:
    var seed = UInt64(20261227)
    var dividend = BigInt(1)
    for i in range(1, 132):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        dividend = dividend * BigInt.from_unsigned(seed | 1) + BigInt(i)
        var divisor = BigInt.from_unsigned(seed | 1)
        check(dividend, divisor)
        check(-dividend, -divisor)
        check(dividend, dividend)
        check(dividend, BigInt(7))


def pattern(count: Int, kind: Int, mut seed: UInt64) -> List[UInt32]:
    # Random, all ones, one high bit, or random runs of extreme words.
    var words = List[UInt32](capacity=count)
    for _ in range(count):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var word = UInt32(seed >> 32)
        if kind == 1 or (kind == 3 and word & 3 == 1):
            word = UInt32.max
        elif kind == 2 or (kind == 3 and word & 3 == 2):
            word = 0
        words.append(word)
    words[count - 1] |= UInt32(1) << 31 if kind == 2 else UInt32(1)
    return words^


def test_recursive_matches_schoolbook() raises:
    var seed = UInt64(424242)
    comptime cut = _RECURSIVE_WORDS
    for n, k in [
        (cut - 1, cut - 1),
        (cut, cut - 1),
        (cut, cut),
        (cut + 1, cut),
        (cut, cut + 1),
        (2 * cut, 2 * cut),
        (2 * cut + 1, 2 * cut + 1),
        (3 * cut + 7, cut),
        (cut + 3, 5 * cut + 2),
        (5 * cut, 2 * cut + 9),
    ]:
        for kind in range(4):
            for top in range(4):
                var b = pattern(n, kind, seed)
                var a = pattern(n + k - 1, top, seed)
                var q, r = _divide_words(a, b)
                var q0, r0 = _divide_schoolbook(a, b)
                assert_equal(q, q0)
                assert_equal(r, r0)


def test_recursive_estimates() raises:
    # Maximum block quotients make the leading halves agree, and small low
    # digits in the dividend force both quotient corrections.
    var one = BigInt(1)
    for size in [160, 161, 320, 333, 641]:
        for b in [
            (one << (32 * size)) - one,
            (one << (32 * size - 1)) + one,
            (one << (32 * size - 1)) + (one << (16 * size)) - one,
            (one << (32 * size)) - (one << (16 * size)),
        ]:
            for k in [size - 1, size, 2 * size + 1]:
                var q = (one << (32 * k)) - one
                var top, rest = (q * b + b - one).div_rem(b)
                assert_equal(top, q)
                assert_equal(rest, b - one)
                var next, zero = (q * b + b).div_rem(b)
                assert_equal(next, q + one)
                assert_equal(zero, BigInt())
                check(-(q * b) - one, b)


def test_small_blocks_by_padding() raises:
    # Exercise the block driver on its own for every short length.
    var seed = UInt64(9)
    for n in range(1, 24):
        for k in range(1, 70, 3):
            var b = pattern(n, k % 4, seed)
            var a = pattern(n + k, (k // 4) % 4, seed)
            var q, r = _divide_long(a, b)
            var q0, r0 = _divide_schoolbook(a, b)
            assert_equal(q, q0)
            assert_equal(r, r0)


def magnitude(var words: List[UInt32]) -> BigInt:
    return BigInt(_words=words^, negative=False)


def euclid(a: BigInt, b: BigInt) raises -> BigInt:
    var x = a.magnitude()
    var y = b.magnitude()
    while y:
        var r = x % y
        x = y^
        y = r^
    return x^


def check_gcd(a: BigInt, b: BigInt) raises:
    # Small cutoffs exercise every level of the recursion on short inputs.
    var g = euclid(a, b)
    assert_equal(magnitude(_gcd_words(a._words, b._words)), g)
    assert_equal(magnitude(_gcd_words[8, 8](a._words, b._words)), g)
    assert_equal(magnitude(_gcd_words[8, 8](b._words, a._words)), g)
    assert_equal(magnitude(_gcd_words[24, 11](a._words, b._words)), g)


def test_half_gcd_patterns() raises:
    var seed = UInt64(77)
    for m in [7, 8, 9, 15, 16, 17, 31, 40, 63, 64, 65, 97, 130]:
        for n in [1, 8, 20, m, m + 1, 3 * m]:
            for kind in range(16):
                var a = magnitude(pattern(m, kind % 4, seed))
                var b = magnitude(pattern(n, kind // 4, seed))
                check_gcd(a, b)
                var g = magnitude(pattern(1 + m // 3, kind % 4, seed))
                a = a * g
                b = b * g
                check_gcd(a, b)
                assert_equal(a.gcd(b) % g, BigInt())


def test_half_gcd_special_pairs() raises:
    var one = BigInt(1)
    # Consecutive Fibonacci numbers need the most divisions.
    var low = one.copy()
    var high = one.copy()
    for i in range(6000):
        var next = low + high
        low = high^
        high = next^
        if i % 397 == 0 or i == 5999:
            check_gcd(high, low)
            check_gcd(high * BigInt(12), low * BigInt(18))
    for size in [8, 9, 33, 64, 100]:
        var power = one << (32 * size)
        # Operands at word boundaries, close together, equal, or multiples.
        for a in [power - one, power.copy(), power + one, (power << 31) - one]:
            for b in [
                a.copy(),
                a - one,
                a + one,
                a * BigInt(3),
                a * (power - one),
                a * (power - one) + one,
                a >> (16 * size),
                (a >> (16 * size)) + one,
                (one << (16 * size)) - one,
                BigInt(),
            ]:
                check_gcd(a, b)


def test_half_gcd_quotients() raises:
    # Build pairs from chosen quotients, so that large ones and runs of ones
    # fall on both sides of each split.
    var seed = UInt64(3)
    for rounds in [20, 60, 150]:
        for kind in range(4):
            var x = magnitude(pattern(2, 0, seed))
            var y = BigInt()
            for i in range(rounds):
                var words = 1 + Int(seed >> 61) if kind == 1 else 1
                var q = magnitude(pattern(words, kind, seed))
                if kind == 0:
                    q = BigInt(1)
                elif kind == 3 and i == rounds // 2:
                    q = magnitude(pattern(rounds // 2, 0, seed))
                var next = q * x + y
                y = x^
                x = next^
            check_gcd(x, y)
            check_gcd(x, y * BigInt(7) + BigInt(1))


def test_half_gcd_reduction() raises:
    # The matrix is unimodular, rebuilds the inputs, and stops in time.
    var seed = UInt64(19)
    for keep in [8, 9, 16, 21, 40, 77]:
        for kind in range(16):
            var a = pattern(2 * keep - 1 - kind % 3, kind % 4, seed)
            var b = pattern(2 * keep - 1 - kind // 5, kind // 4, seed)
            var x = a.copy()
            var y = b.copy()
            var m = _half_gcd[8](x, y, keep)
            var u = magnitude(x^)
            var v = magnitude(y^)
            var p = magnitude(m.a.copy())
            var q = magnitude(m.b.copy())
            var r = magnitude(m.c.copy())
            var s = magnitude(m.d.copy())
            assert_equal(p * s - q * r, BigInt(1))
            assert_equal(p * u + q * v, magnitude(a^))
            assert_equal(r * u + s * v, magnitude(b^))
            var least = BigInt(1) << (32 * keep)
            assert_true(u >= least and v >= least)
            assert_true((u - v).magnitude() < least)


def test_gcd_across_cutoff() raises:
    var seed = UInt64(2718)
    for m in [_HALF_GCD_WORDS - 1, _HALF_GCD_WORDS, _HALF_GCD_WORDS + 1, 1100]:
        for n in [_HALF_GCD_WORDS - 1, m, 2 * m + 5]:
            var a = magnitude(pattern(m, 0, seed))
            var b = magnitude(pattern(n, 3, seed))
            var g = magnitude(pattern(m // 2, 0, seed))
            assert_equal(a.gcd(b), euclid(a, b))
            a = a * g
            b = b * g
            assert_equal(a.gcd(-b), euclid(a, b))
            assert_equal(a.gcd(b) % g, BigInt())


def test_gcd_against_euclid() raises:
    var seed = UInt64(31)
    assert_equal(BigInt().gcd(BigInt()), BigInt())
    assert_equal(BigInt(Int.min).gcd(BigInt()), -BigInt(Int.min))
    for m in range(1, 24):
        for kind in range(4):
            var a = BigInt(_words=pattern(m, kind, seed), negative=m % 2 == 1)
            var b = BigInt(_words=pattern(24 - m, 0, seed), negative=False)
            var g = BigInt(_words=pattern(3, 0, seed), negative=False)
            a = a * g
            b = b * g
            var x = a.magnitude()
            var y = b.magnitude()
            while y:
                var r = x % y
                x = y^
                y = r^
            assert_equal(a.gcd(b), x)
            assert_equal(b.gcd(a), x)
            assert_equal(a.gcd(a), a.magnitude())
            assert_equal(x % g, BigInt())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
