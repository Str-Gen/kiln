from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, BigRational, BigRationalError


def test_sign_and_division() raises:
    for i in range(1, 1025):
        var a = i % 59 - 29
        var b = 1 + i % 79
        var c = i % 83 - 41
        var d = 1 + i % 37
        var x = BigRational(a, b)
        var y = BigRational(c, d)
        var z = x * y
        assert_equal(
            z.numerator().to_int() * b * d, a * c * z.denominator().to_int()
        )
        if c:
            var w = x / y
            assert_equal(
                w.numerator().to_int() * b * c, a * d * w.denominator().to_int()
            )
            assert_equal(w * y, x)
            assert_equal(w, x * y.reciprocal())
        assert_equal(z, y * x)


def test_cross_cancellation() raises:
    var n = (BigInt(1) << 8193) + BigInt(1)
    var p = BigRational(n.copy(), BigInt(17))
    var q = BigRational(BigInt(-51), n.copy())
    assert_equal(p * q, BigRational(-3))
    assert_equal(q / q, BigRational(1))
    assert_equal(p.reciprocal().reciprocal(), p)
    var v = BigRational(1)
    for i in range(1, 513):
        v = v * BigRational(i, i + 1)
    assert_equal(v, BigRational(1, 513))


def test_zero() raises:
    var zero = BigRational()
    var x = BigRational(7, -13)
    assert_equal(x * zero, zero)
    assert_equal(zero / x, zero)
    with assert_raises[BigRationalError]():
        _ = x / zero
    with assert_raises[BigRationalError]():
        _ = zero.reciprocal()
    assert_equal(x, BigRational(-7, 13))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
