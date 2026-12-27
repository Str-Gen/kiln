from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan
from datastructures import ContinuousObjective, random_search, SplitMix64


@fieldwise_init
struct Objective(ContinuousObjective):
    var calls: Int
    var best: Float64
    var fail: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        assert_true(-2 <= x[0] <= 2 and x[1] == 4)
        var score = x[0] * x[0]
        self.best = min(self.best, score)
        if self.calls == self.fail:
            return nan[.float64]()
        return score


def test_history_and_draws() raises:
    var f = Objective(0, 100, -1)
    var lo: List[Float64] = [-2, 4]
    var hi: List[Float64] = [2, 4]
    var r = random_search(f, lo, hi, max_evaluations=131, seed=42)
    assert_equal(f.calls, 131)
    assert_equal(r.score, f.best)
    assert_equal(len(r.history), 131)
    var gen = SplitMix64(42)
    var best = Float64(100)
    for i in range(131):
        var x = Float64(gen.next_word() >> 11) / 9007199254740992.0 * 4 - 2
        _ = gen.next_word()
        best = min(best, x * x)
        assert_equal(r.history[i], best)
    assert_equal(r.score, r.candidate[0] * r.candidate[0])


def test_preconditions() raises:
    var f = Objective(0, 100, 2)
    var lo: List[Float64] = [-2, 4]
    var hi: List[Float64] = [2, 3]
    with assert_raises(contains="MinimizationError.bounds(1)"):
        _ = random_search(f, lo, hi, max_evaluations=10, seed=9)
    hi[1] = 4
    with assert_raises(contains="MinimizationError.budget()"):
        _ = random_search(f, lo, hi, max_evaluations=0, seed=9)
    assert_equal(f.calls, 0)
    with assert_raises(contains="MinimizationError.score(1)"):
        _ = random_search(f, lo, hi, max_evaluations=10, seed=9)
    assert_equal(f.calls, 2)


@fieldwise_init
struct Flat(ContinuousObjective):
    var fail: Bool

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        if self.fail:
            raise Error("stopped by objective")
        return 2.0


def test_ties_and_propagation() raises:
    var lo: List[Float64] = [0]
    var hi: List[Float64] = [1]
    var f = Flat(False)
    var initial = random_search(f, lo, hi, max_evaluations=1, seed=0)
    var repeated = random_search(f, lo, hi, max_evaluations=27, seed=0)
    assert_equal(repeated.candidate, initial.candidate)
    f.fail = True
    with assert_raises(contains="stopped by objective"):
        _ = random_search(f, lo, hi, max_evaluations=2, seed=0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
