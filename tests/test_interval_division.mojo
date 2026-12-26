from std.testing import TestSuite, assert_equal
from std.math import inf, nextafter, sqrt
from datastructures import RealInterval

comptime I = RealInterval


def test_defined_pairs() raises:
    var big = inf[.float64]()
    var x = I(1, 2)
    var y = I(-2, 4)
    var (left, right) = x.split_divide(y)
    assert_equal(left == I(-big, -0.5), True)
    assert_equal(right == I(0.25, big), True)
    assert_equal(x / y == I.whole(), True)
    var (a, b) = (-x).split_divide(y)
    assert_equal(a == I(-big, -0.25), True)
    assert_equal(b == I(0.5, big), True)
    assert_equal((x / I(0)).is_empty(), True)
    assert_equal((x / I()).is_empty(), True)
    assert_equal(I(0) / y == I(0), True)
    assert_equal(I(0, 1) / y == I.whole(), True)
    assert_equal(I(-1, 1) / I(0, 3) == I.whole(), True)
    assert_equal(x / I(0, 4) == right, True)
    assert_equal(x / I(-2, 0) == left, True)
    assert_equal(I(-2, 0) / I(0, 4) == I(-big, 0), True)
    assert_equal(I(-2, 0) / I(-4, 0) == I(0, big), True)
    assert_equal(x / I(1, big) == I(0, 2), True)
    assert_equal(I(-big, -1) / I(-big, -2) == I(0, big), True)
    assert_equal(I(0) / I.whole() == I(0), True)
    var tiny = nextafter(Float64(0), Float64(1))
    var (first, second) = I(tiny).split_divide(I(-4, 4))
    assert_equal(first == I.whole() and second.is_empty(), True)


def test_powers_and_domains() raises:
    var big = inf[.float64]()
    var q = sqrt(Float64(2))
    assert_equal(I(2).sqrt() == I(nextafter(q, Float64(0)), q), True)
    assert_equal(I(4, 9).sqrt() == I(2, 3), True)
    assert_equal(I(-2, 0).sqrt() == I(0), True)
    assert_equal(I(-4, -1).sqrt().is_empty(), True)
    assert_equal(I.whole().sqrt() == I(0, big), True)
    assert_equal(
        I().sqrt().is_empty()
        and I().square().is_empty()
        and I().absolute().is_empty(),
        True,
    )
    for a in range(-10, 11):
        for b in range(a, 11):
            var x = I(Float64(a), Float64(b))
            var m = min(abs(a), abs(b))
            if a <= 0 and b >= 0:
                m = 0
            var n = max(abs(a), abs(b))
            assert_equal(x.absolute() == I(Float64(m), Float64(n)), True)
            assert_equal(x.square() == I(Float64(m * m), Float64(n * n)), True)
            for k in range(max(a, 0), b + 1):
                assert_equal(x.sqrt().contains(sqrt(Float64(k))), True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
