from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.random import Random
from std.memory import bitcast
from datastructures import (
    BinaryObjective,
    DynamicBitSet,
    binary_genetic_algorithm,
)


def model_score(bits: List[Bool]) -> Float64:
    # Weighted mismatch with ties and negative scores.
    var score = -10
    for i in range(len(bits)):
        if bits[i] != (i % 3 == 0):
            score += i % 5 + 1
    return Float64(score)


@fieldwise_init
struct Recorder(BinaryObjective):
    var trace: List[List[Bool]]

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        var bits = List[Bool]()
        for i in range(len(candidate)):
            bits.append(candidate.test(i))
        var score = model_score(bits)
        self.trace.append(bits^)
        return score


# Independent random adapter: derive the specified draws directly from stdlib.
struct ModelRandom:
    var rng: Random[]

    def __init__(out self, seed: UInt64):
        self.rng = Random[](seed=seed)

    def raw(mut self) -> UInt64:
        var block = self.rng.step()
        return UInt64(block[0]) * UInt64(4294967296) + UInt64(block[1])

    def unit(mut self) -> Float64:
        return Float64(self.raw() // 2048) / 9007199254740992.0

    def index(mut self, n: Int) -> Int:
        var bound = UInt64(n)
        while True:
            var draw = self.raw()
            if draw >= (UInt64.MAX % bound + 1) % bound:
                return Int(draw % bound)


def model_parent(
    mut rng: ModelRandom, parents: List[List[Bool]], t: Int
) -> Int:
    var draws = List[Int]()
    for _ in range(t):
        draws.append(rng.index(len(parents)))
    var winner = draws[0]
    for index in draws:
        if model_score(parents[index]) < model_score(parents[winner]):
            winner = index
    return winner


def model_trace(
    d: Int,
    p: Int,
    budget: Int,
    t: Int,
    cr: Float64,
    mutation: Float64,
    seed: UInt64,
) -> List[List[Bool]]:
    var rng = ModelRandom(seed)
    var trace = List[List[Bool]]()
    var parents = List[List[Bool]]()
    for _ in range(p):
        var bits = List[Bool]()
        for _ in range(d):
            bits.append(rng.unit() < 0.5)
        trace.append(bits.copy())
        parents.append(bits^)
    while len(trace) < budget:
        # Independently choose the earliest best in the current population.
        var elite = 0
        for i in range(p):
            if model_score(parents[i]) < model_score(parents[elite]):
                elite = i
        var children = List[List[Bool]]()
        children.append(parents[elite].copy())
        for _ in range(p - 1):
            var a = model_parent(rng, parents, t)
            var b = model_parent(rng, parents, t)
            var cross = rng.unit() < cr
            var cut = d
            if cross and d > 1:
                cut = rng.index(d - 1) + 1
            var child = parents[a].copy()
            for i in range(cut, d):
                child[i] = parents[b][i]
            for i in range(d):
                var flip = rng.unit() < mutation
                child[i] = child[i] != flip
            trace.append(child.copy())
            children.append(child^)
            if len(trace) == budget:
                return trace^
        parents = children^
    return trace^


def test_independent_traces() raises:
    var dimensions: List[Int] = [0, 1, 2, 13, 63, 64, 65, 129]
    var probabilities: List[Float64] = [0.0, 0.37, 1.0]
    for d in dimensions:
        for cr in probabilities:
            for mutation in probabilities:
                for p in range(2, 6):
                    var budget = p * 4 + 1
                    var seed = UInt64(d * 5 + p)
                    var objective = Recorder(List[List[Bool]]())
                    var result = binary_genetic_algorithm(
                        objective,
                        d,
                        seed=seed,
                        max_evaluations=budget,
                        population_size=p,
                        tournament_size=p + 1,
                        crossover_probability=cr,
                        mutation_probability=mutation,
                    )
                    var expected = model_trace(
                        d, p, budget, p + 1, cr, mutation, seed
                    )
                    assert_equal(len(objective.trace), budget)
                    var best = 0
                    for i in range(budget):
                        assert_equal(objective.trace[i], expected[i])
                        if model_score(expected[i]) < model_score(
                            expected[best]
                        ):
                            best = i
                    assert_equal(result.score, model_score(expected[best]))
                    for j in range(d):
                        assert_equal(
                            result.candidate.test(j), expected[best][j]
                        )
                    assert_equal(result.evaluations, budget)
                    assert_equal(result.generations, (budget - p) // (p - 1))
                    assert_equal(result.termination, "evaluation_budget")


@fieldwise_init
struct Constant(BinaryObjective):
    var calls: Int
    var value: Float64
    var fail_at: Int

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        self.calls += 1
        if self.calls == self.fail_at:
            raise Error("deliberate objective failure")
        return self.value


def test_budget_prefix_defaults_and_ownership() raises:
    for budget in range(4, 15):
        var short = Recorder(List[List[Bool]]())
        var long = Recorder(List[List[Bool]]())
        var a = binary_genetic_algorithm(
            short,
            65,
            seed=UInt64.MAX,
            max_evaluations=budget,
            population_size=4,
        )
        var b = binary_genetic_algorithm(
            long,
            65,
            seed=UInt64.MAX,
            max_evaluations=15,
            population_size=4,
            mutation_probability=1.0 / 65.0,
        )
        for i in range(budget):
            assert_equal(short.trace[i], long.trace[i])
        assert_equal(a.generations, (budget - 4) // 3)
        var snapshot = a.copy()
        a.candidate.flip(0)
        assert_true(a.candidate.test(0) != snapshot.candidate.test(0))
        assert_true(b.score <= snapshot.score)


def test_ties_and_target_precedence() raises:
    var first = Constant(0, -3, 0)
    var later = Constant(0, -3, 0)
    var a = binary_genetic_algorithm(
        first,
        65,
        seed=0,
        max_evaluations=4,
        population_size=4,
        target_score=-3.0,
    )
    var b = binary_genetic_algorithm(
        later, 65, seed=0, max_evaluations=31, population_size=4
    )
    assert_equal(a.evaluations, 1)
    assert_equal(a.generations, 0)
    assert_equal(a.termination, "target_reached")
    for i in range(65):
        assert_equal(a.candidate.test(i), b.candidate.test(i))
    # Find a deterministic improvement after initialization; stop on that exact budget.
    var log = Recorder(List[List[Bool]]())
    var full = binary_genetic_algorithm(
        log, 13, seed=7, max_evaluations=100, population_size=4
    )
    var best = model_score(log.trace[0])
    var improvements = 0
    for i in range(1, len(log.trace)):
        var score = model_score(log.trace[i])
        if score < best:
            best = score
            if i >= 4:
                var objective = Recorder(List[List[Bool]]())
                var stopped = binary_genetic_algorithm(
                    objective,
                    13,
                    seed=7,
                    max_evaluations=i + 1,
                    population_size=4,
                    target_score=score,
                )
                assert_equal(stopped.evaluations, i + 1)
                assert_equal(stopped.generations, (i + 1 - 4) // 3)
                assert_equal(stopped.termination, "target_reached")
                improvements += 1
    assert_true(improvements > 0)


def test_invalid_inputs_before_evaluation() raises:
    var nan = bitcast[.float64](UInt64(0x7FF8000000000000))
    var inf = bitcast[.float64](UInt64(0x7FF0000000000000))
    var objective = Constant(0, 0, 0)
    for mode in range(8):
        var d = 5
        var p = 4
        var budget = 8
        var t = 3
        var cr = Float64(0.8)
        var mutation = Float64(0.1)
        var target = Float64(0)
        if mode == 0:
            d = -1
        elif mode == 1:
            p = 1
        elif mode == 2:
            budget = 3
        elif mode == 3:
            t = 0
        elif mode == 4:
            cr = nan
        elif mode == 5:
            mutation = inf
        elif mode == 6:
            target = nan
        else:
            p = Int.MAX
            budget = Int.MAX
        with assert_raises():
            _ = binary_genetic_algorithm(
                objective,
                d,
                seed=0,
                max_evaluations=budget,
                population_size=p,
                tournament_size=t,
                crossover_probability=cr,
                mutation_probability=mutation,
                target_score=target,
            )
    var bad: List[Float64] = [-0.1, 1.1, nan, inf, -inf]
    for value in bad:
        with assert_raises():
            _ = binary_genetic_algorithm(
                objective,
                5,
                seed=0,
                max_evaluations=40,
                mutation_probability=value,
            )
        with assert_raises():
            _ = binary_genetic_algorithm(
                objective,
                5,
                seed=0,
                max_evaluations=40,
                crossover_probability=value,
            )
        var nonfinite = Constant(0, value, 0)
        if value != -0.1 and value != 1.1:
            with assert_raises():
                _ = binary_genetic_algorithm(
                    nonfinite, 5, seed=0, max_evaluations=40
                )
            assert_equal(nonfinite.calls, 1)
    assert_equal(objective.calls, 0)


def test_objective_errors_and_empty_default() raises:
    for fail_at in range(1, 9):
        var objective = Constant(0, 0, fail_at)
        with assert_raises():
            _ = binary_genetic_algorithm(
                objective, 0, seed=0, max_evaluations=8, population_size=2
            )
        assert_equal(objective.calls, fail_at)
    var objective = Constant(0, 4, 0)
    var result = binary_genetic_algorithm(
        objective, 0, seed=0, max_evaluations=8, population_size=2
    )
    assert_equal(len(result.candidate), 0)
    assert_equal(result.score, 4.0)
    assert_equal(result.evaluations, 8)
    assert_equal(result.generations, 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
