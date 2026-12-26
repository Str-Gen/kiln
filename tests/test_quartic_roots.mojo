from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nextafter, inf, nan, sqrt
from std.memory import bitcast
from datastructures import quartic_roots, cubic_roots


def _check(
    a: Float64,
    b: Float64,
    c: Float64,
    d: Float64,
    e: Float64,
    expected: List[Float64],
) raises:
    comptime for width in [1, 2, 4]:
        var roots = quartic_roots[width](a, b, c, d, e)
        assert_equal(len(roots), len(expected))
        for i in range(len(roots)):
            assert_equal(
                bitcast[.uint64](roots[i]), bitcast[.uint64](expected[i])
            )


def test_factored_quartics() raises:
    for i in range(-3, 4):
        for j in range(i, 4):
            for k in range(j, 4):
                for m in range(k, 4):
                    # Multiply two independently formed quadratics.
                    var a = Float64(-i - j)
                    var b = Float64(i * j)
                    var c = Float64(-k - m)
                    var d = Float64(k * m)
                    var s: Float64 = -1 if (i + j + k + m) % 2 else 2
                    _check(
                        s,
                        s * (a + c),
                        s * (b + d + a * c),
                        s * (a * d + b * c),
                        s * b * d,
                        [Float64(i), Float64(j), Float64(k), Float64(m)],
                    )


def test_mixed_multiplicities_and_complex_pairs() raises:
    _check(1, 0, 0, 0, 1, [])
    _check(1, 0, 0, 0, -1, [-1, 1])
    _check(1, 0, 1, 0, 0, [0, 0])
    _check(-1, 0, 0, 0, 0, [0, 0, 0, 0])
    var r = sqrt(Float64(2))
    _check(1, 0, -4, 0, 4, [-r, -r, r, r])
    _check(1, 0, -10, 0, 9, [-3, -1, 1, 3])
    _check(1, 0, -5, 0, 6, [-sqrt(Float64(3)), -r, r, sqrt(Float64(3))])


def test_near_tangencies() raises:
    var down = nextafter(Float64(4), Float64(3))
    var up = nextafter(Float64(4), Float64(5))
    _check(1, 0, -4, 0, up, [])
    var roots = quartic_roots(1, 0, -4, 0, down)
    assert_equal(len(roots), 4)
    assert_true(roots[0] < roots[1] < 0 and 0 < roots[2] < roots[3])
    assert_equal(roots[0], -roots[3])
    assert_equal(roots[1], -roots[2])
    _check(1, 0, -4, 0, down, roots)


def test_degenerate_and_extreme() raises:
    _check(0, 0, 0, 0, -1, [])
    _check(0, 1, 0, -3, 2, [-2, 1, 1])
    _check(0, 1, 1, -2, -3, cubic_roots(1, 1, -2, -3))
    var tiny = bitcast[.float64](UInt64(1))
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    _check(tiny, 0, 0, 0, -tiny, [-1, 1])
    _check(largest, 0, -largest, 0, 0, [-1, 0, 0, 1])
    _check(tiny, 0, -tiny, 0, 0, [-1, 0, 0, 1])
    with assert_raises():
        _ = quartic_roots(0, 0, 0, 0, 0)
    with assert_raises():
        _ = quartic_roots(1, 0, 0, 0, nan[.float64]())
    with assert_raises():
        _ = quartic_roots(1, 0, 0, -inf[.float64](), 0)
    with assert_raises():
        _ = quartic_roots(tiny, 1, 0, 0, 0)


def test_distinct_roots_can_round_together() raises:
    # x^2 (x-1)^2 = 2^-1074. Two roots round to 1, two round to
    # ±2^-537. Reversing the perturbation eliminates all four.
    var tiny = bitcast[.float64](UInt64(1))
    var r = sqrt(tiny)
    _check(1, -2, 1, 0, -tiny, [-r, r, 1, 1])
    _check(1, 2, 1, 0, -tiny, [-1, -1, -r, r])
    _check(1, -2, 1, 0, tiny, [])
    _check(1, 2, 1, 0, tiny, [])


def test_powers_of_two() raises:
    for exponent in range(-268, 256, 17):
        var x = bitcast[.float64](UInt64(1023 + exponent) << 52)
        var q = x * x
        _check(1, 0, 0, 0, -q * q, [-x, x])
        _check(-1, 0, q, 0, 0, [-x, 0, 0, x])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
