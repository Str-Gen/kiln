from std.testing import assert_equal, assert_raises, TestSuite
from std.math import inf, nan
from datastructures import NSGAProblem, moea_d
from datastructures.moea_d import (
    _moead_weights,
    _moead_neighbors,
    _moead_scalar,
)
from datastructures.differential_evolution import _DERandom


@fieldwise_init
struct Integers(NSGAProblem):
    comptime Genome = Int
    var axes: Int
    var calls: Int
    var parents: List[Int]

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        self.calls += 1
        var row = List[Float64]()
        for k in range(self.axes):
            row.append(Float64((x - 3 * k) * (x - 3 * k) - 7))
        return row^

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        self.parents.append(a)
        self.parents.append(b)
        return (a + 2 * b + Int(seed % 17)) % 13 - 3


def test_independent_trace_model() raises:
    # Rank-count neighborhoods and integer Chebyshev recurrence, no production
    # normalization/neighborhood/scalar helpers in the reference calculation.
    for sample in range(100):
        var p = 2 + sample % 7
        var m = 1 + sample % 4
        var t = 1 + sample % p
        var budget = p + sample % (3 * p + 1)
        var initial = List[Int]()
        var weights = List[List[Float64]]()
        for i in range(p):
            initial.append(i - 2)
            var row = List[Float64](length=m, fill=1)
            row[i % m] += 1
            weights.append(row^)
        var problem = Integers(m, 0, List[Int]())
        var got = moea_d(
            problem,
            initial,
            weights,
            objective_count=m,
            neighborhood_size=t,
            seed=UInt64(sample),
            max_evaluations=budget,
        )
        var expected = initial.copy()
        var ideal = List[Int](length=m, fill=10000)
        for x in initial:
            for k in range(m):
                ideal[k] = min(ideal[k], (x - 3 * k) * (x - 3 * k) - 7)
        var rng = _DERandom(UInt64(sample))
        var trace = 0
        for step in range(budget - p):
            var i = step % p
            var distances = List[Int](length=p, fill=0)
            for j in range(p):
                for k in range(m):
                    var d = Int(weights[i][k]) - Int(weights[j][k])
                    distances[j] += d * d
            var neighbors = List[Int](length=t, fill=i)
            for j in range(p):
                if j == i:
                    continue
                var rank = 1
                for h in range(p):
                    if h != i and (
                        distances[h] < distances[j]
                        or (distances[h] == distances[j] and h < j)
                    ):
                        rank += 1
                if rank < t:
                    neighbors[rank] = j
            var a = expected[neighbors[rng.below(t)]]
            var b = expected[neighbors[rng.below(t)]]
            assert_equal(problem.parents[trace], a)
            assert_equal(problem.parents[trace + 1], b)
            trace += 2
            var child = (a + 2 * b + Int(rng.bits() % 17)) % 13 - 3
            for k in range(m):
                ideal[k] = min(ideal[k], (child - 3 * k) * (child - 3 * k) - 7)
            for j in neighbors:
                var child_cost = 0
                var parent_cost = 0
                for k in range(m):
                    var w = Int(weights[j][k])
                    child_cost = max(
                        child_cost,
                        w * ((child - 3 * k) * (child - 3 * k) - 7 - ideal[k]),
                    )
                    parent_cost = max(
                        parent_cost,
                        w
                        * (
                            (expected[j] - 3 * k) * (expected[j] - 3 * k)
                            - 7
                            - ideal[k]
                        ),
                    )
                if child_cost <= parent_cost:
                    expected[j] = child
        assert_equal(got.evaluations, budget)
        assert_equal(problem.calls, budget)
        assert_equal(got.generations, (budget - p) // p)
        for k in range(m):
            assert_equal(got.ideal[k], Float64(ideal[k]))
        for j in range(p):
            assert_equal(got.population[j], expected[j])
            assert_equal(initial[j], j - 2)
            for k in range(m):
                assert_equal(
                    got.scores[j][k],
                    Float64((expected[j] - 3 * k) * (expected[j] - 3 * k) - 7),
                )


def test_geometry_and_numeric_edges() raises:
    var weights: List[List[Float64]] = [
        [1.0, 0.0],
        [0.0, 1.0],
        [1.0, 1.0],
        [2.0, 2.0],
    ]
    var normalized = _moead_weights(weights, 2)
    var neighbors = _moead_neighbors(normalized, 4)
    var expected: List[List[Int]] = [
        [0, 2, 3, 1],
        [1, 2, 3, 0],
        [2, 3, 0, 1],
        [3, 2, 0, 1],
    ]
    for i in range(4):
        for j in range(4):
            assert_equal(neighbors[i][j], expected[i][j])
    var extremes: List[List[Float64]] = [[1.7e308, 1.7e308], [1e-300, 1e-300]]
    var norm = _moead_weights(extremes, 2)
    assert_equal(norm[0][0], 0.5)
    assert_equal(norm[1][1], 0.5)
    var row: List[Float64] = [0.0, 1000000.0]
    var ideal: List[Float64] = [0.0, 0.0]
    assert_equal(_moead_scalar(row, normalized[0], ideal), 1.0)
    var huge: List[Float64] = [1.7e308, 1.7e308]
    var low: List[Float64] = [-1.7e308, -1.7e308]
    assert_equal(_moead_scalar(huge, norm[0], low), 1.7e308)
    with assert_raises():
        _ = _moead_scalar(huge, normalized[0], low)


@fieldwise_init
struct Owned(NSGAProblem):
    comptime Genome = List[Int]
    var calls: Int
    var mode: Int

    def evaluate(mut self, x: List[Int]) raises -> List[Float64]:
        self.calls += 1
        if self.mode == 1:
            return [nan[.float64]()]
        if self.mode == 2:
            return []
        if self.mode == 3:
            raise Error("evaluation failed")
        if self.mode == 4 and self.calls > 2:
            return [inf[.float64]()]
        return [Float64(x[0])]

    def breed(
        mut self, a: List[Int], b: List[Int], seed: UInt64
    ) raises -> List[Int]:
        if self.mode == 5:
            raise Error("variation failed")
        return [-1]


def test_owned_and_callback_errors() raises:
    var initial: List[List[Int]] = [[2], [3]]
    var weights: List[List[Float64]] = [[1.0], [1.0]]
    var problem = Owned(0, 0)
    var result = moea_d(
        problem,
        initial,
        weights,
        objective_count=1,
        neighborhood_size=2,
        seed=1,
        max_evaluations=3,
    )
    assert_equal(result.population[0][0], -1)
    assert_equal(result.population[1][0], -1)
    assert_equal(result.ideal[0], -1.0)
    var copied = result.copy()
    result.population[0][0] = 42
    result.scores[0][0] = 42
    result.ideal[0] = 42
    assert_equal(result.population[1][0], -1)
    assert_equal(result.scores[1][0], -1.0)
    assert_equal(copied.population[0][0], -1)
    assert_equal(copied.scores[0][0], -1.0)
    assert_equal(copied.ideal[0], -1.0)
    assert_equal(initial[0][0], 2)
    for mode in range(1, 6):
        var bad = Owned(0, mode)
        with assert_raises():
            _ = moea_d(
                bad,
                initial,
                weights,
                objective_count=1,
                neighborhood_size=2,
                seed=1,
                max_evaluations=3,
            )
        assert_equal(bad.calls, 3 if mode == 4 else (2 if mode == 5 else 1))


def test_invalid_configuration_before_callbacks() raises:
    var good: List[List[Float64]] = [[1.0], [1.0]]
    var initial: List[List[Int]] = [[0], [1]]
    for mode in range(12):
        var weights = good.copy()
        var population = initial.copy()
        var m = 1
        var t = 1
        var budget = 2
        if mode == 0:
            population.clear()
        elif mode == 1:
            population = [[0]]
        elif mode == 2:
            m = 0
        elif mode == 3:
            t = 0
        elif mode == 4:
            t = 3
        elif mode == 5:
            budget = 1
        elif mode == 6:
            weights.clear()
        elif mode == 7:
            weights[1] = []
        elif mode == 8:
            weights[1][0] = -1
        elif mode == 9:
            weights[1][0] = 0
        elif mode == 10:
            weights[1][0] = inf[.float64]()
        else:
            weights[1][0] = nan[.float64]()
        var problem = Owned(0, 0)
        with assert_raises():
            _ = moea_d(
                problem,
                population,
                weights,
                objective_count=m,
                neighborhood_size=t,
                seed=1,
                max_evaluations=budget,
            )
        assert_equal(problem.calls, 0)


@fieldwise_init
struct Fixed(NSGAProblem):
    comptime Genome = Int
    var tied: Bool

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        if self.tied:
            return [0.0, 0.0]
        if x == 2:
            return [-1.0, 100.0]
        return [Float64(x * 10), Float64(x * 10)]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        return 2


def test_rejected_child_ideal_and_scalar_ties() raises:
    var initial: List[Int] = [0, 1]
    var weights: List[List[Float64]] = [[1.0, 1.0], [1.0, 1.0]]
    var problem = Fixed(False)
    var result = moea_d(
        problem,
        initial,
        weights,
        objective_count=2,
        neighborhood_size=1,
        seed=4,
        max_evaluations=3,
    )
    assert_equal(result.population[0], 0)
    assert_equal(result.population[1], 1)
    assert_equal(result.ideal[0], -1.0)
    assert_equal(result.ideal[1], 0.0)
    assert_equal(result.generations, 0)
    var tied = Fixed(True)
    var ties = moea_d(
        tied,
        initial,
        weights,
        objective_count=2,
        neighborhood_size=1,
        seed=4,
        max_evaluations=3,
    )
    assert_equal(ties.population[0], 2)
    assert_equal(ties.population[1], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
