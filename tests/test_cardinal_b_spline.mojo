"""Compact support, shape identities and a truncated-power model."""

from std.math import comb, factorial, inf, nan, nextafter
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    cardinal_b_spline as basis,
    cardinal_b_spline_many as many,
)


def test_knot_conventions() raises:
    var below = nextafter(Float64(0.5), 0)
    var above = nextafter(Float64(0.5), 1)
    assert_equal(basis[0](below), 1)
    assert_equal(basis[0](0.5), 0.5)
    assert_equal(basis[0](-0.5), 0.5)
    assert_equal(basis[0](above), 0)
    assert_equal(basis[0, 1](below), 0)
    with assert_raises(error=Failure.domain(0)):
        _ = basis[0, 1](-0.5)
    assert_equal(basis[1](0), 1)
    assert_equal(basis[1, 1](-1), 0.5)
    assert_equal(basis[1, 1](1), -0.5)
    assert_equal(basis[1, 1](0), 0)
    assert_equal(basis[1, 1](1.25), 0)
    assert_equal(basis[1, 1](1e-300), -1)
    assert_equal(basis[2](0), 0.75)
    assert_equal(basis[2, 1](0.25), -0.5)
    assert_equal(basis[2, 2](below), -2)
    assert_equal(basis[2, 2](0.5), -0.5)
    assert_equal(basis[2, 2](above), 1)
    assert_equal(basis[2, 2](1.5), 0.5)
    assert_equal(basis[3, 1](0), 0)
    assert_equal(basis[3, 2](0), -2)


def _identities[n: Int, d: Int]() raises:
    var radius = Float64(n + 1) / 2
    for i in range(33):
        var x = Float64(i) / 32
        var total = Float64(0)
        for k in range(-n - 2, n + 3):
            var t = x + Float64(k)
            var a = basis[n, d](t)
            var b = basis[n, d](-t)
            assert_equal(a, -b if d == 1 else b)
            if d == 0:
                assert_true(0 <= a and a <= 1)
            if abs(t) > radius:
                assert_equal(a, 0)
            total += a
        assert_true(abs(total - Float64(1 if d == 0 else 0)) <= 2e-14)
    assert_equal(basis[n, d](Float64.max_finite), 0)


def test_partition_and_symmetry() raises:
    _identities[0, 0]()
    _identities[1, 0]()
    _identities[1, 1]()
    comptime for n in [2, 3, 4, 5, 8, 13, 32, 64]:
        comptime for d in range(3):
            _identities[n, d]()


def test_independent_truncated_powers() raises:
    # On the left half, sum shifted positive-part powers using
    # inclusion-exclusion for the sum of n+1 independent unit boxes.
    comptime for n in [3, 4, 5, 7, 9]:
        comptime for d in range(3):
            for i in range((n + 1) * 16 + 1):
                var t = Float64(i) / 32
                var expected = Float64(0)
                for k in range(Int(t) + 1):
                    var term = Float64(comb(n + 1, k))
                    for _ in range(n - d):
                        term *= t - Float64(k)
                    expected += -term if k % 2 else term
                expected /= Float64(factorial(n - d))
                var y = basis[n, d](t - Float64(n + 1) / 2)
                assert_true(abs(y - expected) <= 5e-14)


def _batch[n: Int, d: Int, w: Int](x: List[Float64]) raises:
    for size in [0, 1, 2, 3, 4, 5, 7, 8, 9, 16, 17, 257]:
        var out = many[n, d, w](x[1 : 1 + size])
        assert_equal(len(out), size)
        for i in range(size):
            assert_equal(out[i], basis[n, d](x[i + 1]))


def test_unaligned_and_tail() raises:
    var x: List[Float64] = [nan[.float64]()]
    for i in range(-128, 129):
        x.append(Float64(i) / 32)
    x.append(inf[.float64]())
    comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
        _batch[0, 0, w](x)
        _batch[1, 1, w](x)
        _batch[2, 2, w](x)
        _batch[3, 0, w](x)
        _batch[5, 1, w](x)
        _batch[8, 2, w](x)


def test_bad_argument() raises:
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.nonfinite_argument(0)):
            _ = basis[7](bad)
        for i in range(17):
            var x = List[Float64](length=19, fill=0)
            x[i + 1] = bad
            x[i + 2] = 0.5
            with assert_raises(error=Failure.nonfinite_argument(i)):
                _ = many[0, 1, 8](x[1:])
            x[i + 1] = -0.5
            x[i + 2] = bad
            with assert_raises(error=Failure.domain(i)):
                _ = many[0, 1, 8](x[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
