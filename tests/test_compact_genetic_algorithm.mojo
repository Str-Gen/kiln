from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.random import Random
from std.math import isfinite
from datastructures import (
    CompactGAObjective,
    DynamicBitSet,
    compact_genetic_algorithm,
)


@fieldwise_init
struct Recorder(CompactGAObjective):
    var trace: List[List[Bool]]
    var constant: Bool

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        var bits = List[Bool]()
        var score = Float64(0)
        for j in range(len(candidate)):
            bits.append(candidate.test(j))
            if bits[j]:
                score += Float64((j % 5) - 2)
        self.trace.append(bits^)
        if self.constant:
            return -7.0
        return score


def model_score(bits: List[Bool], constant: Bool) -> Float64:
    if constant:
        return -7.0
    var score = 0
    for j in range(len(bits)):
        if bits[j]:
            score += (j % 5) - 2
    return Float64(score)


def test_integer_frequency_oracle() raises:
    # Integer counts on an eighths grid: no production sampler/update helpers.
    var dimensions: List[Int] = [0, 1, 13, 63, 64, 65]
    var seeds: List[UInt64] = [0, 17, UInt64.max]
    for dimension in dimensions:
        for seed in seeds:
            for constant in [False, True]:
                for budget in range(1, 20):
                    var objective = Recorder(List[List[Bool]](), constant)
                    var result = compact_genetic_algorithm(
                        objective,
                        dimension,
                        seed=seed,
                        max_evaluations=budget,
                        virtual_population_size=8,
                        probability_margin=0.125,
                    )
                    var counts = List[Int]()
                    for _ in range(dimension):
                        counts.append(4)
                    var random = Random[](seed=seed)
                    var best_index = 0
                    for i in range(budget):
                        for j in range(dimension):
                            var words = random.step()
                            var bits = (UInt64(words[0]) << 32) | UInt64(
                                words[1]
                            )
                            # Comparing integers is equivalent to uniform < count/8.
                            var sampled = (bits >> 11) < (
                                UInt64(counts[j]) << 50
                            )
                            assert_equal(objective.trace[i][j], sampled)
                        if model_score(
                            objective.trace[i], constant
                        ) < model_score(objective.trace[best_index], constant):
                            best_index = i
                        if i % 2 == 1:
                            var winner = i - 1
                            var loser = i
                            if model_score(
                                objective.trace[i], constant
                            ) < model_score(objective.trace[i - 1], constant):
                                winner = i
                                loser = i - 1
                            for j in range(dimension):
                                counts[j] += Int(objective.trace[winner][j])
                                counts[j] -= Int(objective.trace[loser][j])
                                if counts[j] < 1:
                                    counts[j] = 1
                                if counts[j] > 7:
                                    counts[j] = 7
                    assert_equal(result.evaluations, budget)
                    assert_equal(result.iterations, budget // 2)
                    assert_equal(result.termination, "evaluation_budget")
                    assert_equal(
                        result.score,
                        model_score(objective.trace[best_index], constant),
                    )
                    assert_equal(len(result.candidate), dimension)
                    assert_equal(len(result.probabilities), dimension)
                    for j in range(dimension):
                        assert_equal(
                            result.candidate.test(j),
                            objective.trace[best_index][j],
                        )
                        assert_equal(
                            result.probabilities[j], Float64(counts[j]) / 8.0
                        )


@fieldwise_init
struct OneMax(CompactGAObjective):
    var calls: Int

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        self.calls += 1
        return -Float64(candidate.count())


def test_quality_repeatability_and_ownership() raises:
    for seed in range(4):
        var objective = OneMax(0)
        var repeat = OneMax(0)
        var result = compact_genetic_algorithm(
            objective,
            32,
            seed=UInt64(seed),
            max_evaluations=4000,
            virtual_population_size=50,
            probability_margin=1.0 / 32.0,
            target_score=-32.0,
        )
        var again = compact_genetic_algorithm(
            repeat,
            32,
            seed=UInt64(seed),
            max_evaluations=4000,
            virtual_population_size=50,
            probability_margin=1.0 / 32.0,
            target_score=-32.0,
        )
        assert_equal(result.score, -32.0)
        assert_equal(result.candidate.count(), 32)
        assert_equal(result.termination, "target_reached")
        assert_equal(result.evaluations, objective.calls)
        assert_equal(result.evaluations, again.evaluations)
        assert_equal(result.probabilities, again.probabilities)
        var snapshot = result.copy()
        result.candidate.flip(0)
        result.probabilities[0] = -1
        assert_true(snapshot.candidate.test(0))
        assert_true(snapshot.probabilities[0] >= 1.0 / 32.0)


def test_targets_at_every_improvement_and_pair_boundary() raises:
    var log = Recorder(List[List[Bool]](), False)
    _ = compact_genetic_algorithm(
        log, 13, seed=9, max_evaluations=100, virtual_population_size=8
    )
    var best = Float64(100)
    var stopped_on_first = False
    var stopped_on_second = False
    for i in range(len(log.trace)):
        var score = model_score(log.trace[i], False)
        if score >= best:
            continue
        best = score
        var objective = Recorder(List[List[Bool]](), False)
        var prefix = Recorder(List[List[Bool]](), False)
        var stopped = compact_genetic_algorithm(
            objective,
            13,
            seed=9,
            max_evaluations=i + 1,
            virtual_population_size=8,
            target_score=score,
        )
        var expected = compact_genetic_algorithm(
            prefix,
            13,
            seed=9,
            max_evaluations=i + 1,
            virtual_population_size=8,
        )
        assert_equal(stopped.evaluations, i + 1)
        assert_equal(stopped.iterations, (i + 1) // 2)
        assert_equal(stopped.probabilities, expected.probabilities)
        assert_equal(stopped.termination, "target_reached")
        assert_equal(stopped.score, score)
        stopped_on_first |= i % 2 == 0
        stopped_on_second |= i % 2 == 1
    assert_true(stopped_on_first)
    assert_true(stopped_on_second)


def test_margins_absorption_and_population_limits() raises:
    for margin in [Float64(0.0), 0.125, 0.5]:
        var objective = Recorder(List[List[Bool]](), True)
        var result = compact_genetic_algorithm(
            objective,
            65,
            seed=0,
            max_evaluations=80,
            virtual_population_size=1,
            probability_margin=margin,
        )
        for j in range(65):
            assert_true(result.probabilities[j] >= margin)
            assert_true(result.probabilities[j] <= 1.0 - margin)
            assert_equal(result.candidate.test(j), objective.trace[0][j])
            if margin == 0.5:
                assert_equal(result.probabilities[j], 0.5)
            if margin == 0.0:
                # With K=1 and tied scores, the first different pair fixes a bit.
                var fixed = False
                var value = False
                for i in range(0, 80, 2):
                    if fixed:
                        assert_equal(objective.trace[i][j], value)
                        assert_equal(objective.trace[i + 1][j], value)
                    elif objective.trace[i][j] != objective.trace[i + 1][j]:
                        fixed = True
                        value = objective.trace[i][j]
    var objective = OneMax(0)
    var result = compact_genetic_algorithm(
        objective,
        65,
        seed=0,
        max_evaluations=2,
        virtual_population_size=1 << 52,
    )
    var changed = False
    for p in result.probabilities:
        assert_true(isfinite(p))
        changed |= p != 0.5
    assert_true(changed)


@fieldwise_init
struct Failing(CompactGAObjective):
    var calls: Int
    var fail_at: Int
    var score: Float64

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        self.calls += 1
        if self.calls == self.fail_at:
            raise Error("objective failure")
        return self.score


def test_invalid_arguments_and_scores() raises:
    var nan = Float64("nan")
    var inf = Float64("inf")
    var objective = OneMax(0)
    for dimension in [-1, Int.max]:
        with assert_raises():
            _ = compact_genetic_algorithm(
                objective, dimension, seed=0, max_evaluations=2
            )
    for budget in [-1, 0]:
        with assert_raises():
            _ = compact_genetic_algorithm(
                objective, 1, seed=0, max_evaluations=budget
            )
    for population in [-1, 0, (1 << 52) + 1]:
        with assert_raises():
            _ = compact_genetic_algorithm(
                objective,
                1,
                seed=0,
                max_evaluations=2,
                virtual_population_size=population,
            )
    var bad_margins: List[Float64] = [-0.01, 0.51, nan, inf, -inf]
    for margin in bad_margins:
        with assert_raises():
            _ = compact_genetic_algorithm(
                objective,
                1,
                seed=0,
                max_evaluations=2,
                probability_margin=margin,
            )
    var nonfinite: List[Float64] = [nan, inf, -inf]
    for value in nonfinite:
        with assert_raises():
            _ = compact_genetic_algorithm(
                objective, 1, seed=0, max_evaluations=2, target_score=value
            )
        var failure = Failing(0, 0, value)
        with assert_raises():
            _ = compact_genetic_algorithm(failure, 0, seed=0, max_evaluations=2)
        assert_equal(failure.calls, 1)
    assert_equal(objective.calls, 0)
    for fail_at in range(1, 6):
        var failure = Failing(0, fail_at, 0)
        with assert_raises():
            _ = compact_genetic_algorithm(failure, 0, seed=0, max_evaluations=5)
        assert_equal(failure.calls, fail_at)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
