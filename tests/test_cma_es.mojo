from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import exp, isfinite, log, sqrt, cos
from std.memory import bitcast
from datastructures import ContinuousObjective, cma_es
from datastructures.cma_es import _CMAState, _cma_eigen, _cma_identity
from datastructures.differential_evolution import _DERandom


def close(
    actual: Float64, expected: Float64, tolerance: Float64 = 1e-11
) raises:
    assert_true(
        abs(actual - expected) <= tolerance * max(Float64(1), abs(expected))
    )


@fieldwise_init
struct Recorder(ContinuousObjective):
    var points: List[List[Float64]]
    var mode: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.points.append(x.copy())
        var score = Float64(0)
        for value in x:
            assert_true(isfinite(value))
            score += value * value
        if self.mode == 1:
            return 7 * score + 3
        if self.mode == 2:
            return 5.0
        if self.mode == 3:
            return -Float64(len(self.points))
        if self.mode == 4 and len(self.points) == 3:
            raise Error("objective failure")
        if self.mode == 5 and len(self.points) == 3:
            return bitcast[DType.float64](UInt64(0x7FF8000000000000))
        return score


@fieldwise_init
struct Constant(ContinuousObjective):
    var value: Float64
    var calls: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        return self.value


@fieldwise_init
struct Bowl[dimension: Int](ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        assert_equal(len(x), Self.dimension)
        var total = Float64(0)
        for i in range(Self.dimension):
            var delta = x[i] - Float64(i + 1)
            total += delta * delta
        return total


@fieldwise_init
struct Rotated(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var a = x[0] + x[1] - 3
        var b = x[0] - x[1] - 1
        return a * a + 10000 * b * b


@fieldwise_init
struct Rosenbrock(ContinuousObjective):
    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var a = x[1] - x[0] * x[0]
        var b = 1 - x[0]
        return 100 * a * a + b * b


def test_budget_prefix_best_and_ownership() raises:
    var mean: List[Float64] = [2.0, -3.0, 1.0]
    for budget in range(1, 32):
        var a = Recorder(List[List[Float64]](), 0)
        var b = Recorder(List[List[Float64]](), 0)
        var first = cma_es(
            a,
            mean,
            sigma=1.5,
            seed=7,
            max_evaluations=budget,
            population_size=6,
        )
        var second = cma_es(
            b,
            mean,
            sigma=1.5,
            seed=7,
            max_evaluations=budget + 1,
            population_size=6,
        )
        assert_equal(first.evaluations, budget)
        assert_equal(first.generations, (budget - 1) // 6)
        assert_equal(first.termination, "evaluation_budget")
        var best = Float64(1e300)
        var best_index = 0
        for i in range(budget):
            var value = Float64(0)
            for j in range(3):
                assert_equal(a.points[i][j], b.points[i][j])
                value += a.points[i][j] * a.points[i][j]
            if value < best:
                best = value
                best_index = i
        assert_equal(first.score, best)
        for j in range(3):
            assert_equal(first.candidate[j], a.points[best_index][j])
        var copied = first.copy()
        first.candidate[0] = -999
        assert_equal(copied.candidate[0], a.points[best_index][0])
        assert_equal(mean[0], 2.0)
        assert_equal(len(second.candidate), 3)


def test_initial_sampling_and_rank_invariance() raises:
    var mean: List[Float64] = [1.0, -2.0]
    var a = Recorder(List[List[Float64]](), 0)
    var b = Recorder(List[List[Float64]](), 1)
    var first = cma_es(a, mean, sigma=0.7, seed=99, max_evaluations=90)
    var second = cma_es(b, mean, sigma=0.7, seed=99, max_evaluations=90)
    for i in range(90):
        for j in range(2):
            assert_equal(a.points[i][j], b.points[i][j])
    close(second.score, 7 * first.score + 3)
    var rng = _DERandom(99)
    # Identity covariance gives an independently predictable first population.
    for i in range(1, 7):
        for j in range(2):
            var normal = sqrt(-2 * log(1 - rng.unit())) * cos(
                6.2831853071795864769 * rng.unit()
            )
            close(a.points[i][j], mean[j] + 0.7 * normal)


def test_targets_ties_and_tolerance() raises:
    var mean: List[Float64] = [2.0]
    for stop in range(1, 11):
        var recorder = Recorder(List[List[Float64]](), 3)
        var result = cma_es(
            recorder,
            mean,
            sigma=1.0,
            seed=0,
            max_evaluations=stop,
            population_size=2,
            target_score=-Float64(stop),
        )
        assert_equal(result.termination, "target_reached")
        assert_equal(result.evaluations, stop)
        assert_equal(result.generations, (stop - 1) // 2)
    var constant = Constant(5.0, 0)
    var tied = cma_es(constant, mean, sigma=1.0, seed=0, max_evaluations=51)
    assert_equal(tied.candidate[0], 2.0)
    assert_equal(constant.calls, 51)
    var stopped = cma_es(
        constant,
        mean,
        sigma=0.1,
        seed=0,
        max_evaluations=20,
        step_tolerance=0.1,
    )
    assert_equal(stopped.termination, "step_tolerance")
    assert_equal(stopped.evaluations, 1)
    var target = cma_es(
        constant,
        mean,
        sigma=0.1,
        seed=0,
        max_evaluations=1,
        target_score=5.0,
        step_tolerance=0.1,
    )
    assert_equal(target.termination, "target_reached")

    var shrinking = Bowl[1]()
    var tolerance = cma_es(
        shrinking,
        mean,
        sigma=1.0,
        seed=5,
        max_evaluations=4000,
        population_size=5,
        step_tolerance=1e-6,
    )
    assert_equal(tolerance.termination, "step_tolerance")
    assert_true(tolerance.generations > 0)
    assert_equal(tolerance.evaluations, 1 + 5 * tolerance.generations)


def test_eigen_reconstruction_and_orthogonality() raises:
    for n in range(1, 10):
        # Independent SPD construction A A^T + I, including dense correlations.
        var matrix = List[Float64](length=n * n, fill=0.0)
        for i in range(n):
            for j in range(n):
                for k in range(n):
                    matrix[i * n + j] += Float64((i + 2 * k) % 7 - 3) * Float64(
                        (j + 2 * k) % 7 - 3
                    )
                if i == j:
                    matrix[i * n + j] += 1
        for scale in List[Float64]([1e-200, 1.0, 1e200]):
            var scaled = matrix.copy()
            for i in range(n * n):
                scaled[i] *= scale
            var factors = _cma_eigen(scaled, n)
            for i in range(n):
                for j in range(n):
                    var dot = Float64(0)
                    var reconstructed = Float64(0)
                    for k in range(n):
                        dot += (
                            factors.basis[i * n + k] * factors.basis[j * n + k]
                        )
                        reconstructed += (
                            factors.basis[i * n + k]
                            * (factors.axes[k] / sqrt(scale))
                            * (factors.axes[k] / sqrt(scale))
                            * factors.basis[j * n + k]
                        )
                    close(dot, Float64(i == j))
                    close(reconstructed, matrix[i * n + j])
    var repeated = _cma_eigen(_cma_identity(4), 4)
    for axis in repeated.axes:
        assert_equal(axis, 1.0)


def test_scalar_update_against_independent_recurrence() raises:
    # P=2 has one parent, so mu_eff=1 and c_mu=0; no ranking or matrices needed.
    var initial: List[Float64] = [2.0]
    var state = _CMAState(initial, 0.7, 2)
    var mean = Float64(2)
    var variance = Float64(1)
    var sigma = Float64(0.7)
    var ps = Float64(0)
    var pc = Float64(0)
    var cs = Float64(3.0 / 7.0)
    var cc = Float64(5.0 / 7.0)
    var c1 = Float64(2.0 / 6.29)
    var chi = Float64(1 - 0.25 + 1.0 / 21.0)
    var decay = Float64(1)
    var selected: List[Float64] = [0.2, -0.5, 20.0, -0.3, 0.0, 0.4]
    var saw_false = False
    var saw_true = False
    for value in selected:
        var y = value * sqrt(variance)
        ps = (1 - cs) * ps + sqrt(cs * (2 - cs)) * value
        decay *= (1 - cs) * (1 - cs)
        var h = abs(ps) / sqrt(1 - decay) < 2.4 * chi
        saw_true = saw_true or h
        saw_false = saw_false or not h
        pc = (1 - cc) * pc
        if h:
            pc += sqrt(cc * (2 - cc)) * y
        mean += sigma * y
        var correction = Float64(0)
        if not h:
            correction = cc * (2 - cc) * variance
        variance = (1 - c1) * variance + c1 * (pc * pc + correction)
        sigma *= exp(cs / (1 + cs) * (abs(ps) / chi - 1))
        var steps = List[List[Float64]]()
        steps.append(List[Float64]([y]))
        steps.append(List[Float64]([-999.0]))
        var order: List[Int] = [0, 1]
        var factors = _cma_eigen(state.covariance, 1)
        state.update(steps, order, factors.basis, factors.axes)
        close(state.mean[0], mean)
        close(state.covariance[0], variance)
        close(state.path_sigma[0], ps)
        close(state.path_covariance[0], pc)
        close(state.sigma, sigma)
    assert_true(saw_true and saw_false)


def test_dense_rank_mu_and_symmetric_whitening() raises:
    var initial: List[Float64] = [0.0, 0.0]
    var state = _CMAState(initial, 1.0, 4)
    state.covariance = List[Float64]([2.5, 1.5, 1.5, 2.5])
    var steps = List[List[Float64]]()
    steps.append(List[Float64]([1.0, 2.0]))
    steps.append(List[Float64]([-2.0, 1.0]))
    steps.append(List[Float64]([3.0, -4.0]))
    steps.append(List[Float64]([0.0, 0.0]))
    var order: List[Int] = [1, 0, 3, 2]
    var factors = _cma_eigen(state.covariance, 2)
    var w = log(Float64(2.5)) / (2 * log(Float64(2.5)) - log(Float64(2)))
    var y0 = -2 * w + (1 - w)
    var y1 = w + 2 * (1 - w)
    # C^-1/2 = [[.75,-.25],[-.25,.75]], analytically from eigenvalues 4,1.
    var ps0 = sqrt(state.cs * (2 - state.cs) * state.effective) * (
        0.75 * y0 - 0.25 * y1
    )
    var ps1 = sqrt(state.cs * (2 - state.cs) * state.effective) * (
        -0.25 * y0 + 0.75 * y1
    )
    var h = (
        sqrt(ps0 * ps0 + ps1 * ps1) / sqrt(state.cs * (2 - state.cs))
        < (1.4 + 2.0 / 3.0) * state.chi
    )
    var pc0 = Float64(0)
    var pc1 = Float64(0)
    var retain = 1 - state.c1 - state.cmu
    if h:
        pc0 = sqrt(state.cc * (2 - state.cc) * state.effective) * y0
        pc1 = sqrt(state.cc * (2 - state.cc) * state.effective) * y1
    else:
        retain += state.c1 * state.cc * (2 - state.cc)
    var expected_cross = (
        retain * 1.5 + state.c1 * pc0 * pc1 + state.cmu * (-2 * w + 2 * (1 - w))
    )
    var expected_diag = (
        retain * 2.5 + state.c1 * pc0 * pc0 + state.cmu * (4 * w + (1 - w))
    )
    state.update(steps, order, factors.basis, factors.axes)
    close(state.mean[0], y0)
    close(state.mean[1], y1)
    close(state.path_sigma[0], ps0)
    close(state.path_sigma[1], ps1)
    close(state.covariance[0], expected_diag)
    close(state.covariance[1], expected_cross)
    assert_equal(state.covariance[1], state.covariance[2])


def test_invalid_inputs_and_objective_errors() raises:
    var mean: List[Float64] = [0.0]
    var empty = List[Float64]()
    var objective = Constant(0.0, 0)
    var nan = bitcast[DType.float64](UInt64(0x7FF8000000000000))
    var inf = bitcast[DType.float64](UInt64(0x7FF0000000000000))
    with assert_raises():
        _ = cma_es(objective, empty, sigma=1.0, seed=0, max_evaluations=5)
    with assert_raises():
        _ = cma_es(objective, mean, sigma=1.0, seed=0, max_evaluations=0)
    for population in List[Int]([-1, 0, 1, 9223372036854775807]):
        with assert_raises():
            _ = cma_es(
                objective,
                mean,
                sigma=1.0,
                seed=0,
                max_evaluations=5,
                population_size=population,
            )
    for value in List[Float64]([0.0, -1.0, nan, inf]):
        with assert_raises():
            _ = cma_es(objective, mean, sigma=value, seed=0, max_evaluations=5)
        with assert_raises():
            _ = cma_es(
                objective,
                mean,
                sigma=1.0,
                seed=0,
                max_evaluations=5,
                step_tolerance=value,
            )
    for value in List[Float64]([nan, inf, -inf]):
        with assert_raises():
            _ = cma_es(
                objective,
                mean,
                sigma=1.0,
                seed=0,
                max_evaluations=5,
                target_score=value,
            )
        with assert_raises():
            _ = cma_es(
                objective,
                List[Float64]([value]),
                sigma=1.0,
                seed=0,
                max_evaluations=5,
            )
    assert_equal(objective.calls, 0)
    for value in List[Float64]([nan, inf, -inf]):
        var invalid = Constant(value, 0)
        with assert_raises():
            _ = cma_es(invalid, mean, sigma=1.0, seed=0, max_evaluations=5)
        assert_equal(invalid.calls, 1)
    var failing = Recorder(List[List[Float64]](), 4)
    with assert_raises():
        _ = cma_es(failing, mean, sigma=1.0, seed=0, max_evaluations=8)
    assert_equal(len(failing.points), 3)
    for diagonal in List[Float64]([0.0, -1.0, nan, inf, 1e-16]):
        with assert_raises():
            _ = _cma_eigen(List[Float64]([1.0, 0.0, 0.0, diagonal]), 2)


def test_numerical_errors_do_not_evaluate_nonfinite_points() raises:
    var mean: List[Float64] = [1.7e308, 1.7e308]
    var recorder = Recorder(List[List[Float64]](), 2)
    with assert_raises():
        _ = cma_es(recorder, mean, sigma=1.7e308, seed=99, max_evaluations=20)
    assert_true(len(recorder.points) >= 1 and len(recorder.points) < 20)
    var invalid_later = Recorder(List[List[Float64]](), 5)
    with assert_raises():
        _ = cma_es(
            invalid_later,
            List[Float64]([0.0]),
            sigma=1.0,
            seed=7,
            max_evaluations=10,
        )
    assert_equal(len(invalid_later.points), 3)
    var initial: List[Float64] = [0.0]
    var state = _CMAState(initial, 1.0, 2)
    var steps = List[List[Float64]]()
    steps.append(List[Float64]([1e200]))
    steps.append(List[Float64]([0.0]))
    with assert_raises():
        state.update(
            steps, List[Int]([0, 1]), List[Float64]([1.0]), List[Float64]([1.0])
        )


def check_bowl[n: Int]() raises:
    var objective = Bowl[n]()
    var initial = List[Float64](length=n, fill=-2.0)
    var result = cma_es(
        objective,
        initial,
        sigma=2.0,
        seed=31,
        max_evaluations=10000,
        target_score=1e-12,
    )
    assert_equal(result.termination, "target_reached")
    assert_true(result.score <= 1e-12)
    close(objective.evaluate(result.candidate), result.score)


def test_quality_across_seeds_and_dimensions() raises:
    check_bowl[1]()
    check_bowl[3]()
    check_bowl[8]()
    for seed in range(4):
        var rotated = Rotated()
        var banana = Rosenbrock()
        var initial: List[Float64] = [-3.0, 4.0]
        var a = cma_es(
            rotated,
            initial,
            sigma=2.0,
            seed=UInt64(seed),
            max_evaluations=6000,
            target_score=1e-10,
        )
        var b = cma_es(
            banana,
            initial,
            sigma=1.0,
            seed=UInt64(seed),
            max_evaluations=10000,
            target_score=1e-10,
        )
        assert_equal(a.termination, "target_reached")
        assert_equal(b.termination, "target_reached")
        assert_true(a.score <= 1e-10)
        assert_true(b.score <= 1e-10)
        close(rotated.evaluate(a.candidate), a.score)
        close(banana.evaluate(b.candidate), b.score)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
