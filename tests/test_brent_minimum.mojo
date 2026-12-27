from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nextafter
from datastructures import brent_minimum, MinimizationError


def test_closed_interval() raises:
    for i in range(-48, 49):
        var c = Float64(i) / 8
        var calls = 0
        var outside = False

        def f(x: Float64) {mut calls, mut outside, c} -> Float64:
            calls += 1
            outside = outside or x < -3 or x > 4
            return (x - c) * (x - c)

        var r = brent_minimum(f, -3, 4)
        assert_equal(calls, r.evaluations)
        assert_true(r.converged and not outside)
        assert_true(abs(r.x - max(Float64(-3), min(Float64(4), c))) < 3e-8)
        assert_equal(r.score, (r.x - c) * (r.x - c))
        if c <= -3:
            assert_equal(r.x, -3.0)
        if c >= 4:
            assert_equal(r.x, 4.0)


def test_budget_flat_and_machine_resolution() raises:
    for budget in range(1, 9):
        var r = brent_minimum(
            lambda (x: Float64) -> Float64: abs(x - 0.8),
            -1,
            2,
            max_evaluations=budget,
        )
        assert_equal(r.evaluations, budget)
        assert_true(not r.converged)
    var a = brent_minimum(lambda (x: Float64) -> Float64: Float64(7), -1, 1)
    assert_equal(a.x, -1.0)
    assert_true(a.converged)
    var b = brent_minimum(lambda (x: Float64) -> Float64: x, 2, 2)
    assert_true(b.converged)
    assert_equal(b.evaluations, 1)
    var c = brent_minimum(
        lambda (x: Float64) -> Float64: -x,
        1,
        nextafter(Float64(1), Float64(2)),
        tolerance=1e-30,
    )
    assert_true(c.converged)
    assert_equal(c.x, nextafter(Float64(1), Float64(2)))


def test_extreme_and_nonsmooth() raises:
    for c in [Float64(-0.15), Float64(0), Float64(0.4444)]:

        def slope(x: Float64) {c} -> Float64:
            return abs(x - c)

        var r = brent_minimum(slope, -1, 1, tolerance=1e-12)
        assert_true(r.converged)
        assert_true(abs(r.x - c) <= 1e-12)
    var small = Float64(5e-324)
    var tiny = brent_minimum(
        lambda (x: Float64) -> Float64: abs(x),
        -small * 4,
        small * 5,
        tolerance=small,
    )
    assert_true(tiny.converged and abs(tiny.x) <= small)
    var big = brent_minimum(
        lambda (x: Float64) -> Float64: abs(x), 1e307, 1.1e307
    )
    assert_true(big.converged)
    assert_equal(big.x, Float64(1e307))


def test_invalid() raises:
    def f(x: Float64) -> Float64:
        return x

    with assert_raises(error=MinimizationError.bounds(0)):
        _ = brent_minimum(f, 4, 0)
    with assert_raises(error=MinimizationError.bounds(0)):
        _ = brent_minimum(f, -Float64.max_finite, Float64.max_finite)
    with assert_raises(error=MinimizationError.tolerance()):
        _ = brent_minimum(f, 0, 1, tolerance=0)
    with assert_raises(error=MinimizationError.budget()):
        _ = brent_minimum(f, 0, 1, max_evaluations=0)
    with assert_raises(error=MinimizationError.score(0)):
        _ = brent_minimum(lambda (x: Float64) -> Float64: inf[.float64](), 0, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
