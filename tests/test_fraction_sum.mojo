from std.testing import TestSuite, assert_equal, assert_true
from datastructures import BigInt, BigRational


def test_signed_sum() raises:
    for i in range(1, 2049):
        var a = i % 109 - 54
        var b = 1 + i % 67
        var c = i % 71 - 35
        var d = 1 + i % 137
        var x = BigRational(a, b)
        var y = BigRational(c, d)
        var add = x + y
        var sub = x - y
        assert_equal(
            add.numerator().to_int() * b * d,
            (a * d + b * c) * add.denominator().to_int(),
        )
        assert_equal(
            sub.numerator().to_int() * b * d,
            (a * d - b * c) * sub.denominator().to_int(),
        )
        assert_equal(add - y, x)
        assert_equal(sub + y, x)


def test_shared_and_near_cancellation() raises:
    var one = BigInt(1)
    var g = (one << 4097) + one
    var a = BigRational(g + one, g.copy())
    var b = BigRational(g - one, g.copy())
    assert_equal(a + b, BigRational(2))
    assert_equal(a - b, BigRational(BigInt(2), g.copy()))
    assert_equal(a - a, BigRational())
    assert_equal(a + (-a), BigRational())
    assert_equal(a - BigRational(), a)
    var left = BigRational(one.copy(), g * BigInt(6))
    var right = BigRational(one.copy(), g * BigInt(15))
    assert_equal(left + right, BigRational(BigInt(7), g * BigInt(30)))
    assert_true(left > right)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
