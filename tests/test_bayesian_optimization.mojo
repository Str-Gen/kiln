from std.collections import Span
from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import abs, exp, max, min
from std.memory import bitcast
from datastructures import (
    ContinuousObjective,
    GaussianProcess,
    expected_improvement,
    bayesian_optimization,
)


def close(
    actual: Float64, expected: Float64, tolerance: Float64 = 1e-10
) raises:
    assert_true(
        abs(actual - expected) <= tolerance * max(Float64(1), abs(expected))
    )


def test_prior_and_single_observation() raises:
    var points = List[List[Float64]]()
    var values = List[Float64]()
    var x: List[Float64] = [0.5, 0.0]
    var prior = GaussianProcess(
        points, values, dimension=2, prior_mean=3.0, signal_variance=2.0
    )
    var prediction = prior.predict(x)
    close(prediction.mean, 3.0)
    close(prediction.variance, 2.0)
    var padded: Array[Float64, 3] = [99.0, 0.5, 0.0]
    var point_view = Span(padded).as_imm()[1:3]
    close(prior.predict(point_view).mean, 3.0)
    points.append(x.copy())
    values.append(5.0)
    var model = GaussianProcess(
        points,
        values,
        dimension=2,
        length_scale=0.5,
        prior_mean=3.0,
        signal_variance=2.0,
        noise_variance=0.25,
        jitter=0.0,
    )
    close(model.predict(point_view).mean, model.predict(x).mean)
    close(model.predict(point_view).variance, model.predict(x).variance)
    with assert_raises():
        _ = model.predict(point_view[0:0])
    for i in range(20):
        x[0] = Float64(i) / 10
        var kernel = 2 * exp(-2 * (x[0] - 0.5) ** 2)
        prediction = model.predict(x)
        close(prediction.mean, 3 + kernel * 2 / 2.25)
        close(prediction.variance, 2 - kernel * kernel / 2.25)
    var copied = model.copy()
    var moved = copied^
    points[0][0] = 999.0
    values[0] = -999.0
    close(moved.predict(x).mean, model.predict(x).mean)
    close(model.predict(x).mean, 3 + 2 * exp(-2 * (x[0] - 0.5) ** 2) * 2 / 2.25)


def test_two_by_two_inverse_oracle() raises:
    # Independent closed-form inverse, rather than a second Cholesky routine.
    var points: List[List[Float64]] = [[-0.5, 1.0], [0.75, 0.0]]
    var values: List[Float64] = [2.0, -1.0]
    var model = GaussianProcess(
        points,
        values,
        dimension=2,
        length_scale=0.7,
        signal_variance=1.5,
        noise_variance=0.1,
        jitter=0.0,
        prior_mean=0.25,
    )
    var diagonal = Float64(1.6)
    var cross = 1.5 * exp(-0.5 * (1.25**2 + 1.0) / (0.7**2))
    var determinant = diagonal * diagonal - cross * cross
    var alpha0 = (diagonal * 1.75 + cross * 1.25) / determinant
    var alpha1 = (-cross * 1.75 - diagonal * 1.25) / determinant
    for i in range(-10, 11):
        var x: List[Float64] = [Float64(i) / 5, 0.2]
        var k0 = 1.5 * exp(-0.5 * ((x[0] + 0.5) ** 2 + 0.8**2) / (0.7**2))
        var k1 = 1.5 * exp(-0.5 * ((x[0] - 0.75) ** 2 + 0.2**2) / (0.7**2))
        var predicted = model.predict(x)
        close(predicted.mean, 0.25 + k0 * alpha0 + k1 * alpha1)
        close(
            predicted.variance,
            1.5
            - (diagonal * (k0 * k0 + k1 * k1) - 2 * cross * k0 * k1)
            / determinant,
        )


def test_duplicates_and_interpolation() raises:
    var points: List[List[Float64]] = [[0.0], [0.3], [0.9]]
    var values: List[Float64] = [0.1, -0.5, 2.0]
    var exact = GaussianProcess(points, values, dimension=1, jitter=0.0)
    for i in range(3):
        close(exact.predict(points[i]).mean, values[i])
        close(exact.predict(points[i]).variance, 0.0)
    points.append(points[0].copy())
    values.append(values[0])
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=1, jitter=0.0)
    var regularized = GaussianProcess(points, values, dimension=1)
    close(regularized.predict(points[0]).mean, values[0], 1e-8)
    assert_true(regularized.predict(points[0]).variance >= 0)


def test_ei_against_integral_and_limits() raises:
    close(expected_improvement(2.0, 0.0, 1.0), 0.0)
    close(expected_improvement(-2.0, 0.0, 1.0, exploration=0.5), 2.5)
    close(expected_improvement(1.0, 4.0, 1.0), 0.7978845608028654)
    close(expected_improvement(100.0, 1.0, 0.0), 0.0)
    close(expected_improvement(-100.0, 1.0, 0.0), 100.0)
    close(expected_improvement(-1e300, 1e-300, 0.0), 1e300)
    # Midpoint integration against standard-normal density, no CDF formula.
    for j in range(-6, 7):
        var mean = Float64(j) / 2
        var integral = Float64(0)
        var step = Float64(0.001)
        for i in range(20000):
            var z = -10 + (Float64(i) + 0.5) * step
            integral += (
                max(Float64(0), 0.7 - 0.1 - mean - 1.3 * z)
                * exp(-z * z / 2)
                * 0.3989422804014327
                * step
            )
        close(
            expected_improvement(mean, 1.69, 0.7, exploration=0.1),
            integral,
            1e-7,
        )


@fieldwise_init
struct Recorder(ContinuousObjective):
    var points: List[List[Float64]]

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.points.append(x.copy())
        return (x[0] - 0.37) ** 2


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
        if self.calls == 3:
            raise Error("simulation failure")
        return 1.0


def test_budget_prefix_bounds_and_best() raises:
    var lower: List[Float64] = [-1.0, 7.0]
    var upper: List[Float64] = [1.0, 7.0]
    for budget in range(2, 10):
        var first = Recorder(List[List[Float64]]())
        var second = Recorder(List[List[Float64]]())
        var a = bayesian_optimization(
            first,
            lower,
            upper,
            seed=42,
            max_evaluations=budget,
            initial_samples=2,
            acquisition_population=4,
            acquisition_evaluations=20,
        )
        var b = bayesian_optimization(
            second,
            lower,
            upper,
            seed=42,
            max_evaluations=budget + 1,
            initial_samples=2,
            acquisition_population=4,
            acquisition_evaluations=20,
        )
        assert_equal(a.evaluations, budget)
        assert_equal(len(first.points), budget)
        assert_equal(len(second.points), budget + 1)
        assert_equal(a.termination, "evaluation_budget")
        var best = 0
        for i in range(budget):
            assert_equal(first.points[i][0], second.points[i][0])
            assert_equal(first.points[i][1], 7.0)
            assert_true(first.points[i][0] >= -1 and first.points[i][0] <= 1)
            if (first.points[i][0] - 0.37) ** 2 < (
                first.points[best][0] - 0.37
            ) ** 2:
                best = i
        close(a.score, (first.points[best][0] - 0.37) ** 2)
        assert_equal(a.candidate[0], first.points[best][0])
        assert_true(b.score <= a.score)
        var copied = a.copy()
        a.candidate[0] = 123.0
        assert_equal(copied.candidate[0], first.points[best][0])
    assert_equal(lower[0], -1.0)
    assert_equal(upper[1], 7.0)


def test_acquisition_improves_small_objective() raises:
    var objective = Recorder(List[List[Float64]]())
    var lower: List[Float64] = [-1.0]
    var upper: List[Float64] = [1.0]
    var result = bayesian_optimization(
        objective,
        lower,
        upper,
        seed=42,
        max_evaluations=15,
        initial_samples=3,
        acquisition_evaluations=200,
    )
    assert_true(result.score < 1e-4)
    var initial_best = Float64(100)
    for i in range(3):
        initial_best = min(initial_best, (objective.points[i][0] - 0.37) ** 2)
    assert_true(result.score < initial_best)


def test_fixed_box_ties_target_and_failure() raises:
    var bounds: List[Float64] = [3.0]
    var objective = Constant(4.0, 0)
    var result = bayesian_optimization(
        objective,
        bounds,
        bounds,
        seed=1,
        initial_samples=1,
        max_evaluations=4,
        acquisition_population=4,
        acquisition_evaluations=4,
    )
    assert_equal(objective.calls, 4)
    assert_equal(result.candidate[0], 3.0)
    var early = bayesian_optimization(
        objective,
        bounds,
        bounds,
        seed=1,
        initial_samples=1,
        max_evaluations=1,
        target_score=Float64(4.0),
    )
    assert_equal(early.termination, "target_reached")
    assert_equal(early.evaluations, 1)
    var failing = Failing(0)
    with assert_raises():
        _ = bayesian_optimization(
            failing,
            bounds,
            bounds,
            seed=1,
            initial_samples=1,
            max_evaluations=4,
            acquisition_population=4,
            acquisition_evaluations=4,
        )
    assert_equal(failing.calls, 3)
    var bad = Constant(bitcast[.float64](UInt64(0x7FF0000000000000)), 0)
    with assert_raises():
        _ = bayesian_optimization(
            bad, bounds, bounds, seed=1, initial_samples=1, max_evaluations=1
        )
    assert_equal(bad.calls, 1)


def test_invalid_configuration_before_objective() raises:
    var objective = Constant(0.0, 0)
    var lower: List[Float64] = [0.0]
    var upper: List[Float64] = [1.0]
    var empty = List[Float64]()
    var nan = bitcast[.float64](UInt64(0x7FF8000000000000))
    with assert_raises():
        _ = bayesian_optimization(
            objective, empty, empty, seed=0, max_evaluations=5
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, empty, seed=0, max_evaluations=5
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, upper, lower, seed=0, max_evaluations=5
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=4
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective,
            lower,
            upper,
            seed=0,
            max_evaluations=5,
            initial_samples=0,
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective,
            lower,
            upper,
            seed=0,
            max_evaluations=5,
            acquisition_population=3,
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective,
            lower,
            upper,
            seed=0,
            max_evaluations=5,
            acquisition_evaluations=19,
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5, length_scale=0.0
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective,
            lower,
            upper,
            seed=0,
            max_evaluations=5,
            signal_variance=-1.0,
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5, jitter=-1.0
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5, exploration=-1.0
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5, prior_mean=nan
        )
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5, target_score=nan
        )
    upper[0] = nan
    with assert_raises():
        _ = bayesian_optimization(
            objective, lower, upper, seed=0, max_evaluations=5
        )
    assert_equal(objective.calls, 0)


def test_gp_and_ei_invalid_inputs() raises:
    var points: List[List[Float64]] = [[0.0]]
    var values: List[Float64] = [1.0]
    var empty = List[Float64]()
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=0)
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=2)
    with assert_raises():
        _ = GaussianProcess(points, empty, dimension=1)
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=1, noise_variance=-1.0)
    var model = GaussianProcess(points, values, dimension=1)
    with assert_raises():
        _ = model.predict(empty)
    var nan = bitcast[.float64](UInt64(0x7FF8000000000000))
    values[0] = nan
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=1)
    values[0] = 1.0
    points[0][0] = nan
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=1)
    with assert_raises():
        _ = model.predict(points[0])
    with assert_raises():
        _ = expected_improvement(0.0, -1.0, 0.0)
    with assert_raises():
        _ = expected_improvement(nan, 1.0, 0.0)
    with assert_raises():
        _ = expected_improvement(0.0, 1.0, 0.0, exploration=-1.0)
    with assert_raises():
        _ = expected_improvement(-1e308, 1.0, 1e308)


def test_extreme_coordinates_and_storage_guards() raises:
    var points: List[List[Float64]] = [[-1e308]]
    var values: List[Float64] = [1.0]
    var query: List[Float64] = [1e308]
    var model = GaussianProcess(
        points, values, dimension=1, length_scale=1e308, jitter=0.0
    )
    close(model.predict(query).mean, exp(Float64(-2)))
    close(model.predict(query).variance, 1 - exp(Float64(-4)))
    var objective = Constant(0.0, 0)
    with assert_raises():
        _ = bayesian_optimization(
            objective, points[0], query, seed=0, max_evaluations=5
        )
    query[0] = 0.0
    points[0][0] = 0.0
    with assert_raises():
        _ = bayesian_optimization(
            objective, query, query, seed=0, max_evaluations=1 << 62
        )
    with assert_raises():
        _ = GaussianProcess(
            points,
            values,
            dimension=1,
            signal_variance=1e308,
            noise_variance=1e308,
        )
    values[0] = 1e308
    with assert_raises():
        _ = GaussianProcess(points, values, dimension=1, prior_mean=-1e308)
    assert_equal(objective.calls, 0)


@fieldwise_init
struct Countdown(ContinuousObjective):
    var calls: Int

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        self.calls += 1
        return -Float64(self.calls)


def test_later_target_and_first_tie() raises:
    # Stateful scores here test accounting only, not optimization quality.
    var objective = Countdown(0)
    var lower: List[Float64] = [0.0]
    var upper: List[Float64] = [1.0]
    var result = bayesian_optimization(
        objective,
        lower,
        upper,
        seed=8,
        max_evaluations=4,
        initial_samples=2,
        acquisition_population=4,
        acquisition_evaluations=4,
        target_score=Float64(-4.0),
    )
    assert_equal(result.evaluations, 4)
    assert_equal(result.score, -4.0)
    assert_equal(result.termination, "target_reached")
    var constant = Constant(1.0, 0)
    var first = bayesian_optimization(
        constant, lower, upper, seed=9, max_evaluations=1, initial_samples=1
    )
    var later = bayesian_optimization(
        constant,
        lower,
        upper,
        seed=9,
        max_evaluations=4,
        initial_samples=1,
        acquisition_population=4,
        acquisition_evaluations=4,
    )
    assert_equal(first.candidate[0], later.candidate[0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
