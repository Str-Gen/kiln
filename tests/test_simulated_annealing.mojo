from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from std.random import Random
from std.math import exp
from std.memory import bitcast
from datastructures import AnnealingProblem, simulated_annealing
from datastructures.simulated_annealing import _annealing_accept


@fieldwise_init
struct Walk(AnnealingProblem):
    comptime Candidate = Int
    var seen: List[Int]
    var parents: List[Int]

    def evaluate(mut self, candidate: Int) raises -> Float64:
        self.seen.append(candidate)
        return Float64(candidate * candidate)

    def propose(mut self, mut candidate: Int, mut rng: Random[]) raises:
        self.parents.append(candidate)
        var words = rng.step()
        candidate += 2 * Int(words[0] % 2) - 1


def test_independent_transition_model() raises:
    # Model uses exp probabilities; library uses log and caches scores.
    for seed in range(8):
        for budget in range(1, 45):
            var problem = Walk(List[Int](), List[Int]())
            var result = simulated_annealing(
                problem,
                3,
                seed=UInt64(seed),
                max_evaluations=budget,
                initial_temperature=8.0,
                cooling_rate=0.8,
                minimum_temperature=0.1,
            )
            var rng = Random[](seed=UInt64(seed))
            var current = 3
            var best = 3
            var accepted = 0
            var temperature = Float64(8)
            assert_equal(problem.seen[0], 3)
            for i in range(1, budget):
                assert_equal(problem.parents[i - 1], current)
                var words = rng.step()
                var trial = current + 2 * Int(words[0] % 2) - 1
                assert_equal(problem.seen[i], trial)
                words = rng.step()
                var bits = (UInt64(words[0]) << 32) | UInt64(words[1])
                var unit = Float64((bits >> 11) + 1) / 9007199254740992.0
                var difference = Float64(trial * trial - current * current)
                if difference <= 0 or unit < exp(-difference / temperature):
                    current = trial
                    accepted += 1
                    if current * current < best * best:
                        best = current
                temperature *= 0.8
                if temperature < 0.1:
                    temperature = 0.1
            assert_equal(result.candidate, best)
            assert_equal(result.score, Float64(best * best))
            assert_equal(result.evaluations, budget)
            assert_equal(result.accepted_moves, accepted)
            assert_equal(len(problem.seen), budget)
            assert_equal(len(problem.parents), budget - 1)
            assert_equal(result.termination, "evaluation_budget")


@fieldwise_init
struct Owned(AnnealingProblem):
    comptime Candidate = List[Int]
    var calls: Int
    var mode: Int

    def evaluate(mut self, candidate: List[Int]) raises -> Float64:
        self.calls += 1
        if self.mode == 1:
            return bitcast[.float64](UInt64(0x7FF8000000000000))
        if self.mode == 2 and self.calls > 1:
            raise Error("evaluation failed")
        if self.mode == 4 and self.calls > 1:
            return bitcast[.float64](UInt64(0x7FF0000000000000))
        if len(candidate) == 0:
            return 0.0
        return Float64(candidate[0])

    def propose(mut self, mut candidate: List[Int], mut rng: Random[]) raises:
        if self.mode == 3:
            raise Error("proposal failed")
        if len(candidate):
            candidate[0] -= 1


def test_owned_empty_target_and_errors() raises:
    var initial: List[Int] = [5, 9]
    var problem = Owned(0, 0)
    var result = simulated_annealing(
        problem, initial, seed=0, max_evaluations=5, target_score=1.0
    )
    assert_equal(result.candidate[0], 1)
    assert_equal(result.evaluations, 5)
    assert_equal(result.accepted_moves, 4)
    assert_equal(result.termination, "target_reached")
    var copied = result.copy()
    result.candidate[0] = 100
    assert_equal(copied.candidate[0], 1)
    assert_equal(initial[0], 5)
    var immediate = simulated_annealing(
        problem, initial, seed=0, max_evaluations=1, target_score=5.0
    )
    assert_equal(immediate.evaluations, 1)
    assert_equal(immediate.termination, "target_reached")
    var empty = List[Int]()
    var tied = simulated_annealing(problem, empty, seed=0, max_evaluations=9)
    assert_equal(len(tied.candidate), 0)
    assert_equal(tied.accepted_moves, 8)
    for mode in range(1, 5):
        var failing = Owned(0, mode)
        with assert_raises():
            _ = simulated_annealing(failing, initial, seed=0, max_evaluations=2)
        assert_equal(initial[0], 5)


def test_invalid_configuration_before_callbacks() raises:
    var problem = Owned(0, 0)
    var initial = List[Int]()
    var nan = bitcast[.float64](UInt64(0x7FF8000000000000))
    var inf = bitcast[.float64](UInt64(0x7FF0000000000000))
    for budget in range(-1, 1):
        with assert_raises():
            _ = simulated_annealing(
                problem, initial, seed=0, max_evaluations=budget
            )
    var invalid: List[Float64] = [0.0, -1.0, nan, inf]
    for value in invalid:
        with assert_raises():
            _ = simulated_annealing(
                problem,
                initial,
                seed=0,
                max_evaluations=1,
                initial_temperature=value,
            )
        with assert_raises():
            _ = simulated_annealing(
                problem,
                initial,
                seed=0,
                max_evaluations=1,
                minimum_temperature=value,
            )
        with assert_raises():
            _ = simulated_annealing(
                problem, initial, seed=0, max_evaluations=1, cooling_rate=value
            )
    with assert_raises():
        _ = simulated_annealing(
            problem, initial, seed=0, max_evaluations=1, minimum_temperature=2.0
        )
    with assert_raises():
        _ = simulated_annealing(
            problem, initial, seed=0, max_evaluations=1, cooling_rate=1.01
        )
    for value in [nan, inf]:
        with assert_raises():
            _ = simulated_annealing(
                problem, initial, seed=0, max_evaluations=1, target_score=value
            )
    assert_equal(problem.calls, 0)


def test_acceptance_extremes() raises:
    assert_true(_annealing_accept(1.0, 0.0, 1.0, 1.0))
    assert_true(_annealing_accept(1.0, 1.0, 1.0, 1.0))
    assert_false(_annealing_accept(0.0, 1.0, 1.0, 1.0))
    assert_true(_annealing_accept(0.0, 1.0, 1.0, 0.1))
    assert_false(_annealing_accept(0.0, 1.0, 1.0, 0.9))
    assert_true(_annealing_accept(-1e308, 1e308, 1e308, 0.1))
    assert_false(_annealing_accept(-1e308, 1e308, 1e308, 0.9))
    assert_false(_annealing_accept(0.0, 1e308, 1e-300, 0.1))


@fieldwise_init
struct Permutation(AnnealingProblem):
    comptime Candidate = List[Int]

    def evaluate(mut self, candidate: List[Int]) raises -> Float64:
        var seen = List[Bool](length=4, fill=False)
        var total = 0
        var elapsed = 0
        for item in candidate:
            assert_true(item >= 1 and item <= 4)
            assert_false(seen[item - 1])
            seen[item - 1] = True
            elapsed += item
            total += elapsed
        assert_equal(len(candidate), 4)
        return Float64(total)

    def propose(mut self, mut candidate: List[Int], mut rng: Random[]) raises:
        var words = rng.step()
        var i = Int(words[0] % 4)
        var j = Int(words[1] % 4)
        var saved = candidate[i]
        candidate[i] = candidate[j]
        candidate[j] = saved


def test_permutation_against_exhaustive_optimum() raises:
    var problem = Permutation()
    var optimum = Float64(1000)
    for a in range(1, 5):
        for b in range(1, 5):
            for c in range(1, 5):
                for d in range(1, 5):
                    if a == b or a == c or a == d or b == c or b == d or c == d:
                        continue
                    # Independent total completion time formula.
                    var score = Float64(4 * a + 3 * b + 2 * c + d)
                    if score < optimum:
                        optimum = score
    var initial: List[Int] = [4, 3, 2, 1]
    for seed in range(8):
        var result = simulated_annealing(
            problem,
            initial,
            seed=UInt64(seed),
            max_evaluations=1000,
            initial_temperature=10.0,
            cooling_rate=0.99,
        )
        assert_equal(result.score, optimum)
        assert_equal(problem.evaluate(result.candidate), result.score)
        assert_equal(result.evaluations, 1000)
    assert_equal(initial[0], 4)


@fieldwise_init
struct Plateau(AnnealingProblem):
    comptime Candidate = Int
    var parents: List[Int]

    def evaluate(mut self, candidate: Int) raises -> Float64:
        return 7.0

    def propose(mut self, mut candidate: Int, mut rng: Random[]) raises:
        self.parents.append(candidate)
        candidate += 1


def test_ties_accept_but_preserve_earliest_best() raises:
    var problem = Plateau(List[Int]())
    var result = simulated_annealing(
        problem, 0, seed=0, max_evaluations=6, cooling_rate=1.0
    )
    assert_equal(result.candidate, 0)
    assert_equal(result.accepted_moves, 5)
    for i in range(5):
        assert_equal(problem.parents[i], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
