from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan
from datastructures import gradient_descent_step, MinimizationError


def test_exact_and_aliases() raises:
    for n in range(1, 47):
        var x = List[Float64]()
        var g = List[Float64]()
        for i in range(n):
            x.append(Float64(i - 6))
            g.append(2 * x[i])
        comptime for w in [1, 2, 4, 8]:
            var y = gradient_descent_step[w](x, g, 0.25)
            var z = gradient_descent_step[w](x, x, 0.5)
            assert_equal(y, z)
            for i in range(n):
                assert_equal(y[i], Float64(i - 6) / 2)
                assert_equal(x[i], Float64(i - 6))


def test_shape_and_error_positions() raises:
    var x: List[Float64] = [1, 2, 3, 4, 5]
    var g = x.copy()
    with assert_raises(error=MinimizationError.shape()):
        _ = gradient_descent_step(x, g[:4], 0.5)
    with assert_raises(error=MinimizationError.rate()):
        _ = gradient_descent_step(x, g, -1)
    g[4] = nan[.float64]()
    g[3] = Float64.max_finite
    with assert_raises(error=MinimizationError.overflow(3)):
        _ = gradient_descent_step[8](x, g, 2)
    with assert_raises(error=MinimizationError.component(4)):
        _ = gradient_descent_step[4](x, g, 0.25)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
