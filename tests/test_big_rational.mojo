from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import BigInt, BigRational, BigRationalError


def test_reduce_and_normalize_sign() raises:
    assert_equal(String(BigRational(16, -24)), "-2/3")
    assert_equal(String(BigRational(-7, -1)), "7")
    assert_equal(String(BigRational()), "0")
    assert_false(BigRational(0, -8))
    assert_true(BigRational(-1, 5))
    assert_equal(BigRational(Int.min, Int.min), BigRational(1))
    assert_equal(BigRational(1, Int.min).denominator(), -BigInt(Int.min))
    assert_equal(BigRational(Int.min, -1).numerator(), -BigInt(Int.min))
    with assert_raises[BigRationalError]():
        _ = BigRational(0, 0)
    with assert_raises[BigRationalError]():
        _ = BigRational(BigInt(-2), BigInt())


def test_large_shared_factors_and_copies() raises:
    var keys = Set[BigRational]()
    keys.add(BigRational(-7, 9))
    for k in [1, 32, 63, 64, 127, 255, 513, 2048, 8191]:
        var g = ((BigInt(1) << k) - BigInt(1)) << k
        var reduced = BigRational(g * BigInt(-77), g * BigInt(99))
        assert_true(reduced in keys)
        var same = reduced.copy()
        reduced = BigRational(BigInt(), -g)
        assert_equal(reduced.denominator(), BigInt(1))
        assert_equal(same.numerator(), BigInt(-7))
        assert_equal(same.denominator(), BigInt(9))
        assert_equal(same.sign(), -1)
        assert_true(same < reduced)
        assert_true(-same > reduced)


def test_native_normalization() raises:
    for x in range(-50, 51):
        for d in range(1, 35):
            var a = abs(x)
            var b = d
            while b:
                a, b = b, a % b
            var f = BigRational(-x, -d)
            assert_equal(f.numerator().to_int(), x // a)
            assert_equal(f.denominator().to_int(), d // a)
            assert_equal(f < BigRational(2, 7), 7 * x < 2 * d)
            assert_equal(f == BigRational(2, 7), 7 * x == 2 * d)


def test_borrow_tracks_component_storage() raises:
    var owner = BigRational(1, 2)
    ref part = owner.numerator()
    var snapshot = part.copy()
    owner = BigRational(2, 3)
    assert_equal(part, BigInt(2))
    assert_equal(snapshot, BigInt(1))


def _reduction(x: BigInt, y: BigInt) raises:
    var a = x.magnitude()
    var b = y.magnitude()
    # Full divisions form an independent reference for grouped steps.
    while b:
        var rem = a % b
        a = b^
        b = rem^
    var p = BigRational(x.copy(), y.copy())
    assert_equal(p.numerator() * a, x.copy() if y.sign() > 0 else -x)
    assert_equal(p.denominator() * a, y.magnitude())


def test_large_quotients_and_matched_prefixes() raises:
    var one = BigInt(1)
    var a = one.copy()
    var b = one.copy()
    for i in range(3072):
        var c = a + b
        a = b^
        b = c^
        if i % 199 == 0:
            var factor = (one << (i % 81)) + one
            _reduction(a * factor, -(b * factor))
    for k in range(63, 196):
        var t = one << k
        for sign in [-1, 1]:
            var y = t + BigInt(sign)
            _reduction(t, y)
            _reduction(y * (one << 31) - one, y)
            _reduction(t * (t + one) + BigInt(sign), t)
            _reduction(y * BigInt(3), y * BigInt(5))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
