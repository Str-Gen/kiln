from std.testing import TestSuite, assert_equal
from datastructures import extended_gcd, gcd_magnitude

comptime Wide = SIMD[DType.int128, 1]


def _check(a: Int64, b: Int64) raises:
    var result = extended_gcd(a, b)
    assert_equal(result.gcd, gcd_magnitude(a, b))
    assert_equal(Wide(a) * result.x + Wide(b) * result.y, Wide(result.gcd))


def test_small_pairs() raises:
    for a in range(-48, 49):
        for b in range(-48, 49):
            var divisor = 0
            for d in range(1, max(abs(a), abs(b)) + 1):
                if a % d == 0 and b % d == 0:
                    divisor = d
            assert_equal(extended_gcd(Int64(a), Int64(b)).gcd, UInt64(divisor))
            _check(Int64(a), Int64(b))
    var zero = extended_gcd(0, 0)
    assert_equal(zero.gcd, UInt64(0))
    assert_equal(zero.x, Wide(1))
    assert_equal(zero.y, Wide(0))


def test_extremes() raises:
    var values: List[Int64] = [Int64.min, Int64.max, -1, 0, 1, 2, 3]
    for a in values:
        for b in values:
            _check(a, b)
    var a = Int64(1)
    var b = Int64(1)
    while a <= Int64.max - b:
        _check(a, b)
        _check(-b, a)
        var next = a + b
        a = b
        b = next


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
