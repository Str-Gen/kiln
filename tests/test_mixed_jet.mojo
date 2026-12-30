"""Mixed partial seeds, packed symmetry and independent lanes."""

from std.collections import Array
from std.math import nan, inf, iota
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DifferentiationError, MixedJet, TaylorJet


def _coordinates[d: Int, w: Int]() raises:
    comptime J = MixedJet[d, w]
    var v = iota[.float64, w](-2.0)
    for k in range(d):
        var x = J.variable(v, k)
        var a = x + x - J(v)
        for lane in range(w):
            assert_equal(a.value()[lane], v[lane])
        for i in range(d):
            var grad = a.first(i)
            for lane in range(w):
                assert_equal(grad[lane], Float64(2 if i == k else 0))
            for j in range(d):
                var h = a.second(i, j)
                for lane in range(w):
                    assert_equal(h[lane], 0.0)


def test_dimensions_and_independent_axes() raises:
    comptime for w in [1, 2, 4, 8]:
        _coordinates[1, w]()
        _coordinates[3, w]()
        _coordinates[16, w]()


def test_seed_from_plain_arrays() raises:
    var g: Array[Float64, 3] = [3, 4, 5]
    var h: Array[Float64, 6] = [7, 11, 13, 17, 19, 23]
    var x = MixedJet[3].seeded(2, g, h)
    assert_equal(x.first(1), 4.0)
    assert_equal(x.second(0, 2), 17.0)
    assert_equal(x.second(2, 2), 23.0)


def test_arbitrary_seeds_and_packed_symmetry() raises:
    comptime J = MixedJet[5]
    var g = J.Gradient(fill=0)
    var h = J.Curvature(fill=0)
    var k = 0
    for i in range(5):
        g[i] = Float64(5 - i)
        for j in range(i + 1):
            h[k] = Float64(100 * i + j + 1)
            k += 1
    var a = J.seeded(3, g, h)
    g[1] = 1000
    h[2] = 1000
    var b = -a - a
    var c = b + a
    var gradient = a.gradient()
    gradient[0] = 23
    assert_equal(a.first(0), 5.0)
    for i in range(5):
        assert_equal(c.first(i), Float64(i - 5))
        for j in range(5):
            var want = Float64(100 * max(i, j) + min(i, j) + 1)
            assert_equal(a.second(i, j), want)
            assert_equal(b.second(i, j), -2 * want)
            assert_equal(c.second(i, j), -want)
    assert_equal(a.value(), 3.0)
    assert_equal(c.value(), -3.0)


def test_single_direction_matches_taylor_jet() raises:
    for i in range(-32, 33):
        var x = Float64(i) / 8
        var a = MixedJet[1].variable(x, 0)
        var b = TaylorJet[2].variable(x)
        var f = -a - a + MixedJet[1](3)
        var y = -b - b + TaylorJet[2](3)
        assert_equal(f.value(), y.value())
        assert_equal(f.first(0), y.derivative(1))
        assert_equal(f.second(0, 0), y.derivative(2))


def test_invalid_axes_and_seeds() raises:
    comptime J = MixedJet[2, 4]
    comptime E = DifferentiationError
    var v = J.Vector(1)
    var x = J.variable(v, 0)
    for k in [Int.min, -1, 2, Int.max]:
        with assert_raises(error=E.invalid_derivative(k)):
            _ = J.variable(v, k)
        with assert_raises(error=E.invalid_derivative(k)):
            _ = x.first(k)
        with assert_raises(error=E.invalid_derivative(k)):
            _ = x.second(1, k)
        with assert_raises(error=E.invalid_derivative(k)):
            _ = x.second(k, 1)
    for bad in [
        nan[DType.float64](),
        inf[DType.float64](),
        -inf[DType.float64](),
    ]:
        for lane in range(4):
            var invalid = v
            invalid[lane] = bad
            var g = J.Gradient(fill=v)
            var h = J.Curvature(fill=v)
            with assert_raises(error=E.nonfinite_input()):
                _ = J(invalid)
            g[0] = invalid
            with assert_raises(error=E.nonfinite_input()):
                _ = J.seeded(v, g, h)
            g[0] = v
            h[1] = invalid
            with assert_raises(error=E.nonfinite_input()):
                _ = J.seeded(v, g, h)
    var h = J.Curvature(fill=v)
    h[2][2] = 1e308
    var huge = J.seeded(v, J.Gradient(fill=v), h)
    with assert_raises(error=E.nonfinite_result()):
        _ = huge + huge
    assert_equal(huge.second(1, 1)[2], Float64(1e308))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
