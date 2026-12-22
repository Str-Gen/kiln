"""Independent analytic and integer models for numerical integration."""

from std.math import inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import composite_trapezoid, QuadratureError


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
