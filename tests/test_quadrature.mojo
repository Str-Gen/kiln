"""Independent analytic and integer models for numerical integration."""

from std.math import log, sqrt, exp, inf, nan, ldexp
from std.memory import bitcast
from datastructures.quadrature import _finite_node
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    tanh_sinh,
    tanh_sinh_distances,
    QuadratureResult,
    QuadratureStatus,
    gauss_legendre,
    composite_trapezoid,
    QuadratureError,
)


def test_trapezoid_integer_paths_and_reversal() raises:
    var state = UInt64(20261222)
    for n in range(258):
        var x = List[Float64]()
        var y = List[Float64]()
        var total = 0
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            x.append(Float64(Int(state >> 58) - 32))
            y.append(Float64(Int(state >> 33) % 4097 - 2048))
            if i:
                total += (Int(x[i]) - Int(x[i - 1])) * (
                    Int(y[i]) + Int(y[i - 1])
                )
        var a = x.copy()
        var b = y.copy()
        assert_equal(composite_trapezoid(x, y), Float64(total) / 2)
        assert_equal(x, a)
        assert_equal(y, b)
        x.reverse()
        y.reverse()
        assert_equal(composite_trapezoid(x, y), -Float64(total) / 2)


def test_trapezoid_affine_repeats_and_refinement() raises:
    var x: List[Float64] = [-9, -1.5, 0, 0, 1, 7.25, 10.5, 7]
    var y = List[Float64]()
    for t in x:
        y.append(2 * t - 3)
    assert_equal(composite_trapezoid(x, y), (49 - 21) - (81 + 27))
    assert_equal(composite_trapezoid(x, x), (49 - 81) / 2)
    var jumps: List[Float64] = [0, 1, 1, 2]
    var vals: List[Float64] = [1, 1, 3, 3]
    assert_equal(composite_trapezoid(jumps, vals), 4)
    var prev = Float64(0)
    for level in range(13):
        var n = 1 << level
        var nodes = List[Float64]()
        var squares = List[Float64]()
        for i in range(n + 1):
            var t = Float64(i) / Float64(n)
            nodes.append(t)
            squares.append(t * t)
        var err = composite_trapezoid(nodes, squares) - Float64(1) / 3
        assert_true(abs(err - Float64(1) / Float64(6 * n * n)) < 1e-16)
        if level:
            assert_true(abs(prev - 4 * err) < 4e-16)
        prev = err


def test_trapezoid_extreme_cancellation_and_rounding() raises:
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var x: List[Float64] = [-high, high]
    var y: List[Float64] = [0.5, 0.5]
    assert_equal(composite_trapezoid(x, y), high)
    assert_equal(composite_trapezoid(x, x), 0)
    y[0] = 1
    y[1] = 1
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = composite_trapezoid(x, y)
    y[0] = tiny
    y[1] = 0
    assert_equal(composite_trapezoid(x, y), high * tiny)
    var a: List[Float64] = [0, high, high, 0, 0, 1]
    var b: List[Float64] = [high, high, high, high, 1, 1]
    assert_equal(composite_trapezoid(a, b), 1)
    var xs: List[Float64] = [0, 1, 1, 2]
    var half = ldexp(Float64(1), Int32(-53))
    var ys: List[Float64] = [1, 1, half, half]
    assert_equal(composite_trapezoid(xs, ys), 1)
    ys[2] = 3 * half
    ys[3] = 3 * half
    assert_equal(composite_trapezoid(xs, ys), 1 + 4 * half)
    var sub: List[Float64] = [0, tiny, 0, tiny]
    assert_equal(composite_trapezoid(xs, sub), tiny)
    assert_equal(composite_trapezoid(Span(xs)[:2], Span(sub)[:2]), 0)
    sub[1] = -tiny
    assert_equal(
        bitcast[.uint64](composite_trapezoid(Span(xs)[:2], Span(sub)[:2])),
        UInt64(1) << 63,
    )


def test_trapezoid_invalid_and_guarded() raises:
    var x: List[Float64] = [0, 1, 1]
    var y: List[Float64] = [1, 2, 3]
    with assert_raises(error=QuadratureError.length_mismatch):
        _ = composite_trapezoid(x, Span(y)[:2])
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        y[2] = bad
        with assert_raises(error=QuadratureError.nonfinite_input):
            _ = composite_trapezoid(x, y)
        with assert_raises(error=QuadratureError.nonfinite_input):
            _ = composite_trapezoid(Span(y)[2:], Span(x)[2:])
        assert_equal(composite_trapezoid(Span(x)[:2], Span(y)[:2]), 1.5)


def _monomial(x: Float64, d: Int) -> Float64:
    var y = Float64(1)
    for _ in range(d):
        y *= x
    return y


def _moments[order: Int]() raises:
    for d in range(2 * order):
        var points = List[Float64]()

        def f(x: Float64) {mut points, d} -> Float64:
            points.append(x)
            return _monomial(x, d)

        var got = gauss_legendre[order](f, -1, 1)
        var expected = Float64(0) if d % 2 else Float64(2) / Float64(d + 1)
        assert_true(abs(got - expected) <= 6e-15)
        assert_equal(len(points), order)
        for i in range(order):
            assert_true(-1 < points[i] and points[i] < 1)
            assert_equal(points[i], -points[order - i - 1])
            if i:
                assert_true(points[i - 1] < points[i])
        var shifted = gauss_legendre[order](lambda x {d}: _monomial(x, d), 0, 1)
        assert_true(abs(shifted - Float64(1) / Float64(d + 1)) < 5e-15)
        var reversed_result = gauss_legendre[order](
            lambda x {d}: _monomial(x, d), 1, 0
        )
        assert_equal(reversed_result, -shifted)


def test_gaussian_moments_and_call_counts() raises:
    comptime for k in range(1, 17):
        _moments[k]()
    # Degree 2k generally exceeds the rule's precision.
    assert_equal(gauss_legendre[1](lambda x: x * x, -1, 1), 0)
    assert_true(
        abs(gauss_legendre[2](lambda x: x * x * x * x, -1, 1) - 0.4) > 0.1
    )


def test_gaussian_transformed_and_extreme_bounds() raises:
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    assert_equal(
        gauss_legendre[7](lambda unused: Float64(0.5), -high, high), high
    )
    assert_equal(
        gauss_legendre[4](lambda unused {high}: high, 0, tiny), high * tiny
    )
    assert_equal(
        gauss_legendre[4](lambda unused {tiny}: tiny, 0, high), high * tiny
    )
    assert_equal(gauss_legendre[3](lambda x: x, -high, high), 0)
    assert_equal(gauss_legendre[9](lambda unused: Float64(1), 0, tiny), tiny)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = gauss_legendre[4](lambda unused: Float64(1), -high, high)
    for n in range(-10, 11):
        var a = Float64(n) / 4
        var b = a + 2
        var value = gauss_legendre[16](lambda x: exp(x), a, b)
        assert_true(abs(value - (exp(b) - exp(a))) <= 4e-15 * value)


def test_gaussian_endpoint_validation_and_callback_failure() raises:
    var calls = 0

    def counted(x: Float64) {mut calls} -> Float64:
        calls += 1
        return x

    assert_equal(gauss_legendre[8](counted, 1, 1), 0)
    for bad in [nan[.float64](), -inf[.float64](), inf[.float64]()]:
        with assert_raises(error=QuadratureError.nonfinite_input):
            _ = gauss_legendre[8](counted, bad, 0)
        with assert_raises(error=QuadratureError.nonfinite_input):
            _ = gauss_legendre[8](counted, 0, bad)
    assert_equal(calls, 0)
    for target in range(1, 9):
        var count = 0

        def fail_at(x: Float64) {mut count, target} -> Float64:
            count += 1
            if count == target:
                return nan[.float64]() if target % 2 else inf[.float64]()
            return x

        with assert_raises(error=QuadratureError.nonfinite_evaluation):
            _ = gauss_legendre[8](fail_at, -2, 3)
        assert_equal(count, target)


def _expect_integral(r: QuadratureResult, expected: Float64) raises:
    assert_equal(r.status, QuadratureStatus.converged)
    assert_true(
        abs(r.value - expected) <= 4e-12 * max(Float64(1), abs(expected))
    )
    assert_true(r.error_estimate <= 1e-12 * max(Float64(1), abs(r.value)))
    assert_true(r.evaluations <= 24577)


def test_tanh_sinh_endpoint_singularities() raises:
    for n in range(-16, 17):
        var b = ldexp(Float64(1), Int32(n))
        _expect_integral(tanh_sinh(lambda x: 1 / sqrt(x), 0, b), 2 * sqrt(b))
        _expect_integral(tanh_sinh(lambda x: log(x), b, 0), b * (1 - log(b)))
        _expect_integral(
            tanh_sinh_distances(lambda l, r: 1 / (sqrt(l) * sqrt(r)), 0, b),
            3.141592653589793,
        )
        _expect_integral(
            tanh_sinh_distances(lambda l, r: log(r), b, 0), b * (1 - log(b))
        )
    _expect_integral(tanh_sinh_distances(lambda l, r: 1 / sqrt(r), 7, 3), -4)
    _expect_integral(tanh_sinh(lambda x: x * x, 3, -2), -35 / Float64(3))
    _expect_integral(tanh_sinh(lambda x: x, -1, 1), 0)
    _expect_integral(
        tanh_sinh(lambda x: sqrt(x) * log(x), 0, 1), -4 / Float64(9)
    )


def test_tanh_sinh_precomputed_nodes() raises:
    for level in range(7):
        var bound = 6 << level
        for k in range(-bound, bound + 1):
            var t = Float64(abs(k)) / Float64(1 << level)
            var (d, w) = _finite_node[True](k, level, t)
            var (delta, weight) = _finite_node[False](k, level, t)
            assert_true(d > 0 and d <= 0.5 and w > 0)
            assert_true(abs(d - delta) <= 2e-13 * delta)
            assert_true(abs(w - weight) <= 2e-13 * weight)


def test_tanh_sinh_budget_and_complete_levels() raises:
    for n in range(50):
        var calls = 0

        def count(l: Float64, r: Float64) {mut calls} -> Float64:
            calls += 1
            if l <= 0 or r <= 0 or abs(l + r - 1) > 1e-15:
                return nan[.float64]()
            return 1 / sqrt(l)

        var r = tanh_sinh_distances(count, 0, 1, max_evaluations=n)
        assert_equal(r.status, QuadratureStatus.exhausted)
        assert_equal(calls, n)
        assert_equal(r.evaluations, calls)
        assert_equal(r.levels, Int(n >= 13) + Int(n >= 25) + Int(n >= 49))
        if n < 13:
            assert_equal(r.value, 0)
        else:
            var completed = (12 << (r.levels - 1)) + 1
            var exact = tanh_sinh_distances(
                lambda x, y: 1 / sqrt(x), 0, 1, max_evaluations=completed
            )
            assert_equal(r.value, exact.value)
        if n < 25:
            assert_equal(r.error_estimate, inf[.float64]())


def test_tanh_sinh_limits_and_validation() raises:
    var calls = 0

    def count(x: Float64) {mut calls} -> Float64:
        calls += 1
        return 1 / sqrt(1 - x)

    var zero = tanh_sinh(count, 1, 1, max_evaluations=0)
    _expect_integral(zero, 0)
    assert_equal(zero.evaluations, 0)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=QuadratureError.nonfinite_input):
            _ = tanh_sinh(count, bad, 0)
        with assert_raises(error=QuadratureError.invalid_tolerance):
            _ = tanh_sinh(count, 1, 1, relative_tolerance=bad)
    for bad in [Float64(-1), Float64(0)]:
        with assert_raises(error=QuadratureError.invalid_tolerance):
            _ = tanh_sinh(
                count, 0, 1, absolute_tolerance=bad, relative_tolerance=0
            )
    with assert_raises(error=QuadratureError.invalid_budget):
        _ = tanh_sinh(count, 0, 1, max_evaluations=-1)
    with assert_raises(error=QuadratureError.invalid_tolerance):
        _ = tanh_sinh(count, 0, 1, relative_tolerance=1.1)
    var narrow = tanh_sinh(count, 1, 1.0000000000000002)
    assert_equal(narrow.status, QuadratureStatus.resolution_limit)
    assert_equal(calls, 0)
    var singular = tanh_sinh(count, 0, 1)
    assert_equal(calls, singular.evaluations)
    assert_equal(singular.status, QuadratureStatus.unresolved_tail)
    assert_true(singular.error_estimate > 1e-12)
    var tiny = tanh_sinh(
        lambda x: exp(x), 0, 1, absolute_tolerance=1e-30, relative_tolerance=0
    )
    assert_equal(tiny.status, QuadratureStatus.resolution_limit)
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = tanh_sinh(count, -high, high)
    with assert_raises(error=QuadratureError.arithmetic_failure):
        _ = tanh_sinh(lambda x {high}: high, 0, 4)
    var trial = 0

    def fail(x: Float64) {mut trial} -> Float64:
        trial += 1
        return nan[.float64]() if trial == 7 else x

    with assert_raises(error=QuadratureError.nonfinite_evaluation):
        _ = tanh_sinh(fail, 0, 1)
    assert_equal(trial, 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
