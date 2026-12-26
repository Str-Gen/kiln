from std.math import nextafter, inf
from std.testing import TestSuite, assert_equal
from datastructures import RealInterval

comptime I = RealInterval


def test_directed_limits() raises:
    var big = inf[.float64]()
    var high = Float64.max_finite
    var u = nextafter(Float64(0), Float64(1))
    var v = nextafter(Float64(1), Float64(2))
    var small = I(u)
    var one = I(1)
    var half = I(0.5)
    assert_equal((one + small) == I(1, v), True)
    assert_equal((one - small) == I(nextafter(Float64(1), Float64(0)), 1), True)
    assert_equal((one + (-one)) == I(0), True)
    assert_equal((small * half) == I(0, u), True)
    assert_equal((small * I(v)) == I(u, 2 * u), True)
    assert_equal((small * I(3)) == I(3 * u), True)
    assert_equal((small / I(3)) == I(0, u), True)
    assert_equal(((-small) / I(2)) == I(-u, 0), True)
    assert_equal((I(3 * u) / small) == I(3), True)
    assert_equal((I(high) + I(high)) == I(high, big), True)
    assert_equal((I(-high) * I(2)) == I(-big, -high), True)
    assert_equal((I(high) / half) == I(high, big), True)
    assert_equal(
        (one / I(3)) == I(Float64(1) / 3, nextafter(Float64(1) / 3, big)), True
    )
    assert_equal((I(0) * I.whole()) == I(0), True)
    assert_equal((I(-big, 0) * I(-big, 0)) == I(0, big), True)
    assert_equal((I.whole() + I(1)) == I.whole(), True)
    assert_equal((I() / I(1)).is_empty(), True)
    assert_equal(
        (I() - one).is_empty()
        and (small + I()).is_empty()
        and (I() * one).is_empty(),
        True,
    )


def test_exact_boxes() raises:
    for a in range(-4, 5):
        for b in range(a, 5):
            var x = I(Float64(a), Float64(b))
            for c in range(-4, 5):
                for d in range(c, 5):
                    var y = I(Float64(c), Float64(d))
                    var low = 100
                    var high = -100
                    for j in range(a, b + 1):
                        for k in range(c, d + 1):
                            low = min(low, j * k)
                            high = max(high, j * k)
                    assert_equal(
                        x + y == I(Float64(a + c), Float64(b + d)), True
                    )
                    assert_equal(
                        x - y == I(Float64(a - d), Float64(b - c)), True
                    )
                    assert_equal(x * y == I(Float64(low), Float64(high)), True)
                    if c > 0 or d < 0:
                        var q = x / y
                        for j in range(a, b + 1):
                            for k in range(c, d + 1):
                                assert_equal(
                                    q.contains(Float64(j) / Float64(k)), True
                                )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
