from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.memory import bitcast
from std.math import isfinite
from datastructures import ContinuousObjective, differential_evolution
from datastructures.differential_evolution import _DERandom, _de_donors


@fieldwise_init
struct Recorder(ContinuousObjective):
    var points: List[List[Float64]]

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.points.append(x.copy())
        var score = Float64(0)
        for value in x:
            score += value * value
        return score


@fieldwise_init
struct Constant(ContinuousObjective):
    var value: Float64
    var calls: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        return self.value


@fieldwise_init
struct Failing(ContinuousObjective):
    var calls: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        if self.calls == 5:
            raise Error("objective failure")
        return 0.0


@fieldwise_init
struct BoundAudit(ContinuousObjective):
    var lower: Float64
    var upper: Float64
    var calls: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        for value in x:
            assert_true(isfinite(value))
            assert_true(value >= self.lower and value <= self.upper)
        return 0.0


@fieldwise_init
struct Rosenbrock(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var a = x[1] - x[0] * x[0]
        var b = 1.0 - x[0]
        return 100.0 * a * a + b * b


def same(a: List[Float64], b: List[Float64]) raises:
    assert_equal(len(a), len(b))
    for i in range(len(a)):
        assert_equal(a[i], b[i])


def score(x: List[Float64]) -> Float64:
    var total = Float64(0)
    for value in x:
        total += value * value
    return total


def test_reproducible_prefix_budget_and_owned_result() raises:
    var lower: List[Float64] = [-2.0, -3.0, 7.0]
    var upper: List[Float64] = [2.0, 3.0, 7.0]
    for budget in range(4, 22):
        var a = Recorder(List[List[Float64]]())
        var b = Recorder(List[List[Float64]]())
        var first = differential_evolution(
            a, lower, upper, seed=0, max_evaluations=budget, population_size=4
        )
        var second = differential_evolution(
            b,
            lower,
            upper,
            seed=0,
            max_evaluations=budget + 1,
            population_size=4,
        )
        assert_equal(first.evaluations, budget)
        assert_equal(len(a.points), budget)
        assert_equal(first.generations, (budget - 4) // 4)
        assert_equal(first.termination, "evaluation_budget")
        assert_true(second.score <= first.score)
        var best = 0
        for i in range(budget):
            same(a.points[i], b.points[i])
            if score(a.points[i]) < score(a.points[best]):
                best = i
            for j in range(3):
                assert_true(a.points[i][j] >= lower[j])
                assert_true(a.points[i][j] <= upper[j])
        assert_equal(first.score, score(a.points[best]))
        same(first.candidate, a.points[best])
        var saved = first.candidate.copy()
        a.points[best][0] = 999.0
        same(first.candidate, saved)
        var copied = first.copy()
        first.candidate[0] = 999.0
        same(copied.candidate, saved)
    assert_equal(lower[0], -2.0)
    assert_equal(upper[0], 2.0)


def test_donors_are_distinct_and_exclude_target() raises:
    for seed in range(12):
        var rng = _DERandom(UInt64(seed))
        for size in range(4, 19):
            for target in range(size):
                var a, b, c = _de_donors(rng, size, target)
                assert_true(
                    a >= 0
                    and a < size
                    and b >= 0
                    and b < size
                    and c >= 0
                    and c < size
                )
                assert_true(a != target and b != target and c != target)
                assert_true(a != b and b != c and a != c)


def test_admissible_trials_and_synchronous_selection() raises:
    # Enumerate *all* distinct donor triples independently of solver RNG.
    # Reconstruct survivors from the logged objective calls at each boundary.
    var lower: List[Float64] = [-1.0, -2.0, -3.0]
    var upper: List[Float64] = [1.0, 2.0, 3.0]
    for probability in range(2):
        var objective = Recorder(List[List[Float64]]())
        var result = differential_evolution(
            objective,
            lower,
            upper,
            seed=91,
            max_evaluations=40,
            population_size=5,
            mutation_factor=0.75,
            crossover_probability=Float64(probability),
        )
        var parents = List[List[Float64]]()
        for i in range(5):
            parents.append(objective.points[i].copy())
        for generation in range(7):
            var survivors = parents.copy()
            for i in range(5):
                var trial = objective.points[5 + generation * 5 + i].copy()
                var admissible = False
                for a in range(5):
                    for b in range(5):
                        for c in range(5):
                            if (
                                a == i
                                or b == i
                                or c == i
                                or a == b
                                or a == c
                                or b == c
                            ):
                                continue
                            for forced in range(3):
                                var matches = True
                                for j in range(3):
                                    var expected = parents[i][j]
                                    if probability == 1 or j == forced:
                                        expected = (
                                            parents[a][j]
                                            + 0.75
                                            * (parents[b][j] - parents[c][j])
                                        ).clamp(lower[j], upper[j])
                                    matches = matches and trial[j] == expected
                                admissible = admissible or matches
                assert_true(admissible)
                if score(trial) < score(parents[i]):
                    survivors[i] = trial.copy()
            parents = survivors^
        assert_equal(result.generations, 7)


def test_fixed_bounds_ties_targets_and_one_dimension() raises:
    var bounds: List[Float64] = [2.0]
    var constant = Constant(3.0, 0)
    var result = differential_evolution(
        constant,
        bounds,
        bounds,
        seed=UInt64.MAX,
        max_evaluations=9,
        population_size=4,
    )
    assert_equal(result.candidate[0], 2.0)
    assert_equal(result.score, 3.0)
    assert_equal(constant.calls, 9)
    var reached = differential_evolution(
        constant,
        bounds,
        bounds,
        seed=0,
        max_evaluations=4,
        population_size=4,
        target_score=Float64(3.0),
    )
    assert_equal(reached.evaluations, 1)
    assert_equal(reached.termination, "target_reached")
    var lower: List[Float64] = [-1.0]
    var upper: List[Float64] = [1.0]
    var trace = Recorder(List[List[Float64]]())
    var initial = differential_evolution(
        trace, lower, upper, seed=2, max_evaluations=4, population_size=4
    )
    var tied = differential_evolution(
        constant,
        lower,
        upper,
        seed=2,
        max_evaluations=25,
        population_size=4,
        crossover_probability=0.0,
    )
    same(tied.candidate, trace.points[0])
    # Endpoint F=2 and CR=1, with finite arithmetic that overflows before clamp.
    lower[0] = 8e307
    upper[0] = 1.6e308
    var audit = BoundAudit(lower[0], upper[0], 0)
    var extreme = differential_evolution(
        audit,
        lower,
        upper,
        seed=12,
        max_evaluations=50,
        population_size=4,
        mutation_factor=2.0,
        crossover_probability=1.0,
    )
    assert_true(
        extreme.candidate[0] >= lower[0] and extreme.candidate[0] <= upper[0]
    )
    assert_equal(audit.calls, 50)


def test_target_in_trial_and_budget_precedence() raises:
    var lower: List[Float64] = [-2.0, -2.0]
    var upper: List[Float64] = [2.0, 2.0]
    var trace = Recorder(List[List[Float64]]())
    var baseline = differential_evolution(
        trace, lower, upper, seed=42, max_evaluations=40, population_size=4
    )
    var best = score(trace.points[0])
    for i in range(1, 4):
        if score(trace.points[i]) < best:
            best = score(trace.points[i])
    var found = False
    for i in range(4, 40):
        var target = score(trace.points[i])
        if target >= best:
            continue
        found = True
        var objective = Recorder(List[List[Float64]]())
        var result = differential_evolution(
            objective,
            lower,
            upper,
            seed=42,
            max_evaluations=i + 1,
            population_size=4,
            target_score=target,
        )
        assert_equal(result.evaluations, i + 1)
        assert_equal(result.generations, (i + 1 - 4) // 4)
        assert_equal(result.termination, "target_reached")
        assert_equal(result.score, target)
        same(result.candidate, trace.points[i])
        best = target
    assert_true(found)


def test_invalid_parameters_make_no_calls() raises:
    var objective = Constant(0.0, 0)
    var lower: List[Float64] = [0.0]
    var upper: List[Float64] = [1.0]
    var empty = List[Float64]()
    var nan = bitcast[.float64](UInt64(0x7FF8000000000000))
    var inf = bitcast[.float64](UInt64(0x7FF0000000000000))
    with assert_raises():
        _ = differential_evolution(
            objective, empty, empty, seed=0, max_evaluations=40
        )
    with assert_raises():
        _ = differential_evolution(
            objective, lower, empty, seed=0, max_evaluations=40
        )
    for population in range(-1, 4):
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=40,
                population_size=population,
            )
    for budget in range(-1, 4):
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=budget,
                population_size=4,
            )
    var bad_f: List[Float64] = [0.0, -1.0, 2.1, nan, inf]
    for value in bad_f:
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=40,
                mutation_factor=value,
            )
    var bad_cr: List[Float64] = [-0.1, 1.1, nan, inf]
    for value in bad_cr:
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=40,
                crossover_probability=value,
            )
    var bad_bounds: List[Float64] = [2.0, nan, inf, -inf]
    for value in bad_bounds:
        lower[0] = value
        with assert_raises():
            _ = differential_evolution(
                objective, lower, upper, seed=0, max_evaluations=40
            )
    lower[0] = -1e308
    upper[0] = 1e308
    with assert_raises():
        _ = differential_evolution(
            objective, lower, upper, seed=0, max_evaluations=40
        )
    lower[0] = 0.0
    upper[0] = 1.0
    for value in bad_bounds:
        if value == 2.0:
            continue
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=40,
                target_score=value,
            )
    with assert_raises():
        _ = differential_evolution(
            objective,
            lower,
            upper,
            seed=0,
            max_evaluations=Int.MAX,
            population_size=Int.MAX,
        )
    assert_equal(objective.calls, 0)


def test_objective_errors_and_nonfinite_scores() raises:
    var lower: List[Float64] = [-1.0]
    var upper: List[Float64] = [1.0]
    var failing = Failing(0)
    with assert_raises():
        _ = differential_evolution(
            failing, lower, upper, seed=0, max_evaluations=10, population_size=4
        )
    assert_equal(failing.calls, 5)
    var values: List[Float64] = [
        bitcast[.float64](UInt64(0x7FF8000000000000)),
        bitcast[.float64](UInt64(0x7FF0000000000000)),
        bitcast[.float64](UInt64(0xFFF0000000000000)),
    ]
    for value in values:
        var objective = Constant(value, 0)
        with assert_raises():
            _ = differential_evolution(
                objective,
                lower,
                upper,
                seed=0,
                max_evaluations=4,
                population_size=4,
            )
        assert_equal(objective.calls, 1)


def test_quality_over_fixed_seed_suite() raises:
    # Empirical regression thresholds for these cases, not convergence proofs.
    var lower: List[Float64] = [-3.0, -3.0]
    var upper: List[Float64] = [3.0, 3.0]
    for seed in range(8):
        var sphere = Recorder(List[List[Float64]]())
        var first = differential_evolution(
            sphere,
            lower,
            upper,
            seed=UInt64(seed),
            max_evaluations=6000,
            population_size=30,
        )
        assert_true(first.score < 1e-12)
        var rosenbrock = Rosenbrock()
        var second = differential_evolution(
            rosenbrock,
            lower,
            upper,
            seed=UInt64(seed),
            max_evaluations=6000,
            population_size=30,
        )
        assert_true(second.score < 1e-8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
