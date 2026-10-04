from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import inf, nan
from datastructures.nsga_ii import NSGAProblem, nsga_ii, pareto_ranking


@fieldwise_init
struct Integers(NSGAProblem):
    comptime Genome = Int
    var calls: Int

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        self.calls += 1
        return [Float64(x * x), Float64((x - 4) * (x - 4))]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        return Int(seed % 9) - 2


def test_ranks_model() raises:
    # Independent repeated-front removal oracle on 200 deterministic matrices.
    var state = UInt64(20261004)
    for sample in range(200):
        var scores = List[List[Float64]]()
        var n = sample % 19
        var m = 1 + sample % 4
        for _ in range(n):
            var row = List[Float64]()
            for _ in range(m):
                state = state * 6364136223846793005 + 1442695040888963407
                row.append(Float64(Int(state % 7) - 3))
            scores.append(row^)
        var got = pareto_ranking(scores)
        var expected = List[Int](length=n, fill=-1)
        var remaining = n
        var rank = 0
        while remaining > 0:
            var front = List[Int]()
            for i in range(n):
                if expected[i] >= 0:
                    continue
                var dominated = False
                for j in range(n):
                    if expected[j] >= 0:
                        continue
                    var better = 0
                    var worse = 0
                    for k in range(m):
                        better += Int(scores[j][k] < scores[i][k])
                        worse += Int(scores[j][k] > scores[i][k])
                    dominated = dominated or (better > 0 and worse == 0)
                if not dominated:
                    front.append(i)
            for i in front:
                expected[i] = rank
                remaining -= 1
            rank += 1
        for i in range(n):
            assert_equal(got.ranks[i], expected[i])
            assert_true(got.crowding[i] >= 0)


def test_crowding() raises:
    var scores: List[List[Float64]] = [
        [0.0, 4.0],
        [1.0, 3.0],
        [2.0, 2.0],
        [3.0, 1.0],
        [4.0, 0.0],
        [5.0, 5.0],
    ]
    var result = pareto_ranking(scores)
    assert_equal(result.ranks[5], 1)
    assert_equal(result.crowding[0], inf[.float64]())
    assert_equal(result.crowding[4], inf[.float64]())
    for i in range(1, 4):
        assert_equal(result.crowding[i], 1.0)
    var equal: List[List[Float64]] = [[1.0], [1.0], [1.0]]
    var tied = pareto_ranking(equal)
    for i in range(3):
        assert_equal(tied.ranks[i], 0)
        assert_equal(tied.crowding[i], 0.0)
    var extreme: List[List[Float64]] = [
        [-1.7e308, 1.7e308],
        [0.0, 0.0],
        [1.7e308, -1.7e308],
    ]
    var wide = pareto_ranking(extreme)
    assert_equal(wide.crowding[1], 2.0)


def test_budget_replay() raises:
    var initial: List[Int] = [-2, 0, 4, 6]
    for budget in range(4, 26):
        var problem = Integers(0)
        var other = Integers(0)
        var a = nsga_ii(
            problem, initial, objective_count=2, seed=7, max_evaluations=budget
        )
        var b = nsga_ii(
            other, initial, objective_count=2, seed=7, max_evaluations=budget
        )
        assert_equal(problem.calls, budget)
        assert_equal(a.evaluations, budget)
        assert_equal(a.generations, (budget - 4 + 3) // 4)
        assert_equal(len(a.population), 4)
        var has_zero = False
        var has_four = False
        for i in range(4):
            assert_equal(a.population[i], b.population[i])
            assert_equal(
                a.scores[i][0], Float64(a.population[i] * a.population[i])
            )
            has_zero = has_zero or a.population[i] == 0
            has_four = has_four or a.population[i] == 4
        assert_true(has_zero and has_four)
    assert_equal(initial[0], -2)
    var bad = Integers(0)
    with assert_raises():
        _ = nsga_ii(bad, initial, objective_count=2, seed=0, max_evaluations=3)
    assert_equal(bad.calls, 0)


def test_invalid_scores() raises:
    var empty = List[List[Float64]]()
    assert_equal(len(pareto_ranking(empty).ranks), 0)
    var zero: List[List[Float64]] = [[]]
    with assert_raises():
        _ = pareto_ranking(zero)
    var ragged: List[List[Float64]] = [[0.0], [1.0, 2.0]]
    with assert_raises():
        _ = pareto_ranking(ragged)
    var singleton: List[List[Float64]] = [[2.0, 7.0]]
    var one = pareto_ranking(singleton)
    assert_equal(one.ranks[0], 0)
    assert_equal(one.crowding[0], 0.0)
    var not_a_number: List[List[Float64]] = [[nan[.float64]()]]
    with assert_raises():
        _ = pareto_ranking(not_a_number)
    var nonfinite: List[List[Float64]] = [[inf[.float64]()]]
    with assert_raises():
        _ = pareto_ranking(nonfinite)


@fieldwise_init
struct OwnedProblem(NSGAProblem):
    comptime Genome = List[Int]
    var calls: Int
    var mode: Int

    def evaluate(mut self, x: List[Int]) raises -> List[Float64]:
        self.calls += 1
        if self.mode == 1:
            return []
        if self.mode == 2:
            raise Error("callback failure")
        return [Float64(x[0])]

    def breed(
        mut self, a: List[Int], b: List[Int], seed: UInt64
    ) raises -> List[Int]:
        return [a[0] - 1]


def test_owned_and_errors() raises:
    var initial: List[List[Int]] = [[2], [3]]
    var problem = OwnedProblem(0, 0)
    var result = nsga_ii(
        problem, initial, objective_count=1, seed=1, max_evaluations=3
    )
    assert_equal(result.population[0][0], 1)
    assert_equal(result.population[1][0], 2)
    var copied = result.copy()
    result.population[0][0] = 100
    assert_equal(copied.population[0][0], 1)
    assert_equal(initial[0][0], 2)
    for mode in range(1, 3):
        var bad = OwnedProblem(0, mode)
        with assert_raises():
            _ = nsga_ii(
                bad, initial, objective_count=1, seed=1, max_evaluations=2
            )
        assert_equal(bad.calls, 1)
    var tiny: List[List[Int]] = [[0]]
    var bad = OwnedProblem(0, 0)
    with assert_raises():
        _ = nsga_ii(bad, tiny, objective_count=1, seed=1, max_evaluations=2)
    with assert_raises():
        _ = nsga_ii(bad, initial, objective_count=0, seed=1, max_evaluations=2)
    assert_equal(bad.calls, 0)


@fieldwise_init
struct FixedChildren(NSGAProblem):
    comptime Genome = Int
    var births: Int

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        return [Float64(x), Float64(4 - x)]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        self.births += 1
        return 2 * self.births - 1


def test_environmental_selection() raises:
    # Combined front x=[0,4,2,1,3]. Endpoints win, all interior distances
    # equal 1, so the original parent x=2 wins the remaining slot.
    var initial: List[Int] = [0, 4, 2]
    var problem = FixedChildren(0)
    var result = nsga_ii(
        problem, initial, objective_count=2, seed=9, max_evaluations=5
    )
    assert_equal(problem.births, 2)
    for i in range(3):
        assert_equal(result.population[i], initial[i])
    assert_equal(result.ranking.crowding[2], 2.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
