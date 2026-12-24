from std.math import gcd, lcm
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import gcd_magnitude, checked_lcm


def test_small_pairs() raises:
    for a in range(-48, 49):
        for b in range(-48, 49):
            var x = abs(a)
            var y = abs(b)
            var divisor = 0
            var multiple = 0
            if x == 0 and y == 0:
                divisor = 0
            else:
                for d in range(1, max(x, y) + 1):
                    if x % d == 0 and y % d == 0:
                        divisor = d
            if x != 0 and y != 0:
                for n in range(1, x * y + 1):
                    if n % x == 0 and n % y == 0:
                        multiple = n
                        break
            assert_equal(gcd_magnitude(Int64(a), Int64(b)), UInt64(divisor))
            assert_equal(checked_lcm(Int64(a), Int64(b)), UInt64(multiple))
            assert_equal(gcd_magnitude(Int64(a), Int64(b)), UInt64(gcd(a, b)))
            assert_equal(checked_lcm(Int64(a), Int64(b)), UInt64(lcm(a, b)))


def test_extrema() raises:
    var high = UInt64(1) << 63
    assert_equal(gcd_magnitude(Int64.min, 0), high)
    assert_equal(gcd_magnitude(0, Int64.min), high)
    assert_equal(gcd_magnitude(Int64.min, Int64.min), high)
    assert_equal(gcd_magnitude(Int64.min, -1), UInt64(1))
    assert_equal(gcd_magnitude(Int64.min, Int64.max), UInt64(1))
    assert_equal(checked_lcm(Int64.min, -1), high)
    assert_equal(checked_lcm(Int64.min, Int64.min), high)
    assert_equal(checked_lcm(0, Int64.min), UInt64(0))
    assert_equal(checked_lcm(Int64.max, 2), UInt64.max - 1)
    with assert_raises():
        _ = checked_lcm(Int64.min, 3)
    with assert_raises():
        _ = checked_lcm(Int64.max, Int64.max - 1)


def test_large_magnitudes_against_euclidean_remainders() raises:
    var s = UInt64(31221)
    for i in range(12000):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int64(s)
        s = s * 6364136223846793005 + 1442695040888963407
        var b = Int64(s)
        if i % 4 == 0:
            b = Int64.min
        elif i % 4 == 1:
            var shift = Int64(i // 4 % 64)
            a <<= shift
            b <<= shift
        var x = UInt64(abs(Scalar[.int128](a)))
        var y = UInt64(abs(Scalar[.int128](b)))
        while y != 0:
            var r = x % y
            x = y
            y = r
        assert_equal(gcd_magnitude(a, b), x)
        assert_equal(gcd_magnitude(b, a), x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
