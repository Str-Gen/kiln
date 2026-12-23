"""Blocked polynomial evaluation, including vector lengths and odd tails."""

from std.math import inf, nan
from std.math.polynomial import polynomial_evaluate
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    Polynomial,
    CheckedIntPolynomialRing,
    FloatPolynomialRing,
    PrimePolynomialField,
    estrin_evaluate,
    estrin_evaluate_many,
)


def _integer[n: Int]() raises:
    comptime R = CheckedIntPolynomialRing
    var a = Array[Int64, n](fill_with=lambda (i: Int): Int64(i % 7 - 3))
    var p = Polynomial[R](Span(a))
    for x in range(-2, 3):
        var value = estrin_evaluate[R](a, Int64(x))
        assert_equal(value, p.evaluate(Int64(x)))
        var expected = Int64(0)
        var power = Int64(1)
        for coeff in a:
            expected += coeff * power
            power *= Int64(x)
        assert_equal(value, expected)


def test_integer_tails_and_policy() raises:
    comptime for n in [0, 1, 2, 3, 7, 8, 17, 33]:
        _integer[n]()
    comptime F = PrimePolynomialField[7]
    var a: Array[UInt64, 5] = [9, 3, 15, 11, 6]
    for k in range(14):
        assert_equal(
            estrin_evaluate[F](a, UInt64(k)),
            Polynomial[F](Span(a)).evaluate(UInt64(k)),
        )


def _batch[n: Int, width: Int]() raises:
    comptime coefficients = Array[Float64, n](
        fill_with=lambda (i: Int): Float64((i * 13 + 19) % 31 - 15) / 17
    )
    var runtime = materialize[coefficients]()
    var input = Array[Float64, 67 + 2 * width](
        fill_with=lambda (i: Int): Float64(i % 67 - 33) / 33
    )
    for count in [0, 1, width - 1, width, width + 1, 2 * width, 65]:
        # A nonzero scalar offset exercises unaligned vector loads.
        var points = Span(input)[1 : count + 1]
        var values = estrin_evaluate_many[width](runtime, points)
        assert_equal(len(values), count)
        for i in range(count):
            var x = input[i + 1]
            var scalar = estrin_evaluate[FloatPolynomialRing](runtime, x)
            assert_equal(bitcast[.uint64](values[i]), bitcast[.uint64](scalar))
            comptime if n > 0:
                var expected = polynomial_evaluate[Span(coefficients)](x)
                assert_true(
                    abs(scalar - expected) <= 1e-12 + 1e-12 * abs(expected)
                )
            else:
                assert_equal(scalar, 0.0)


def test_stdlib_horner_and_widths() raises:
    comptime width = simd_width_of[Float64]()
    _batch[0, width]()
    _batch[1, width]()
    _batch[2, width]()
    _batch[3, width]()
    _batch[8, width]()
    _batch[17, width]()
    _batch[32, width]()
    _batch[33, width]()
    _batch[128, width]()
    _batch[129, width]()
    _batch[130, width]()
    _batch[259, width]()
    comptime for lanes in [1, 2, 4, 8]:
        _batch[7, lanes]()


def test_checked_arithmetic() raises:
    var a: Array[Int64, 2] = [Int64.max, 1]
    with assert_raises():
        _ = estrin_evaluate[CheckedIntPolynomialRing](a, Int64(1))
    # Degree one needs no squared point.
    a = [0, 1]
    assert_equal(
        estrin_evaluate[CheckedIntPolynomialRing](a, Int64.max), Int64.max
    )
    var linear: Array[Float64, 2] = [0, 1]
    var xs: Array[Float64, 5] = [1e308, 1, -0.0, -1, 1e308]
    var result = estrin_evaluate_many[4](linear, Span(xs))
    assert_equal(result[0], 1e308)
    assert_equal(result[4], 1e308)
    assert_equal(bitcast[.uint64](result[2]), UInt64(0))
    xs[0] = 0
    assert_equal(result[0], 1e308)
    var quadratic: Array[Float64, 3] = [1, 0, 1]
    with assert_raises():
        _ = estrin_evaluate[FloatPolynomialRing](quadratic, 1e308)
    # Overflow only in the scalar tail, then only in a full vector.
    with assert_raises():
        _ = estrin_evaluate_many[4](quadratic, Span(xs))
    xs[0] = 1e308
    xs[4] = 0
    with assert_raises():
        _ = estrin_evaluate_many[4](quadratic, Span(xs))
    var tiny: Array[Float64, 2] = [0.0, 0.5]
    var least = bitcast[.float64](UInt64(1))
    assert_equal(estrin_evaluate[FloatPolynomialRing](tiny, least), 0.0)


def test_invalid_even_if_unused() raises:
    var zero = Array[Float64, 0](fill=0)
    var constant: Array[Float64, 1] = [1]
    var points = Array[Float64, 5](fill=1)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises():
            _ = estrin_evaluate[FloatPolynomialRing](zero, bad)
        for k in [0, 4]:
            points[k] = bad
            with assert_raises():
                _ = estrin_evaluate_many[4](constant, Span(points))
            with assert_raises():
                _ = estrin_evaluate_many[4](zero, Span(points))
            points[k] = 1
        var invalid = [Float64(1), bad]
        with assert_raises():
            _ = estrin_evaluate[FloatPolynomialRing](invalid, 0.0)
        with assert_raises():
            _ = estrin_evaluate_many(invalid, Span(zero))


def _compare_vector_horner[width: Int]() raises:
    comptime c = Array[Float64, 9](
        fill_with=lambda (i: Int): Float64(i - 3) / 10
    )
    var coefficients = materialize[c]()
    var points = Array[Float64, width](fill=0)
    var x = SIMD[.float64, width](0)
    for k in range(width):
        x[k] = Float64(k - width // 2) / Float64(width)
        points[k] = x[k]
    var expected = polynomial_evaluate[Span(c)](x)
    var values = estrin_evaluate_many[width](coefficients, Span(points))
    for k in range(width):
        assert_true(
            abs(values[k] - expected[k]) <= 1e-12 + 1e-12 * abs(expected[k])
        )


def test_stdlib_vector_horner() raises:
    _compare_vector_horner[1]()
    _compare_vector_horner[simd_width_of[Float64]()]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
