from std.testing import TestSuite, assert_equal, assert_raises
from std.math import inf
from datastructures import Nesterov, MinimizationError, DifferentiableObjective


@fieldwise_init
struct Bowl(DifferentiableObjective):
    var calls: Int

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        self.calls += 1
        var g = x.copy()
        var y = Float64(0)
        for i in range(len(x)):
            y += x[i] * x[i]
            g[i] *= 2
        return y, g^


def test_lookahead_and_restart() raises:
    var x: List[Float64] = [4, -8, 2]
    comptime for w in [1, 2, 4, 8]:
        var state = Nesterov[w](x, 0.25, 0.5)
        var f = Bowl(0)
        assert_equal(state.advance(f), 84.0)
        assert_equal(state.position()[0], 1.0)
        assert_equal(state.velocity()[0], -2.0)
        var saved = state.copy()
        assert_equal(state.advance(f), 5.25)
        assert_equal(state.position()[0], -0.25)
        assert_equal(state.velocity()[0], -1.5)
        saved.restart()
        assert_equal(saved.velocity()[0], 0.0)
        _ = saved.advance(f)
        assert_equal(saved.position()[0], 0.25)
        assert_equal(f.calls, 3)


def test_atomic_update() raises:
    var x: List[Float64] = [1, 2, 3, 4, 5]
    var state = Nesterov[4](x, 1.0)
    var g = x.copy()
    g[4] = inf[.float64]()
    with assert_raises(error=MinimizationError.component(4)):
        state.step(g)
    g[4] = Float64.max_finite
    with assert_raises(error=MinimizationError.overflow(4)):
        state.step(g)
    for i in range(5):
        assert_equal(state.position()[i], x[i])
        assert_equal(state.velocity()[i], 0)
    with assert_raises(error=MinimizationError.momentum()):
        _ = Nesterov[4](x, 1.0, 1.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
