"""Analytic optima, dense inverse-BFGS oracle, and failure contracts."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import DifferentiableObjective, lbfgs
from datastructures.lbfgs import _LBFGSPair, _lbfgs_direction


@fieldwise_init
struct Quadratic(DifferentiableObjective):
    var calls: Int

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        self.calls += 1
        var value = Float64(0)
        var gradient = List[Float64]()
        for i in range(len(x)):
            var delta = x[i] - Float64(i + 1)
            var weight = Float64(i + 1)
            value += 0.5 * weight * delta * delta
            gradient.append(weight * delta)
        return value, gradient^


def test_quadratics_and_history_eviction() raises:
    for dimension in range(1, 14):
        for memory in range(1, 5):
            var objective = Quadratic(0)
            var initial = List[Float64](length=dimension, fill=-3)
            var result = lbfgs(
                objective, initial, history_size=memory, max_iterations=500
            )
            assert_equal(result.termination, "converged")
            assert_equal(result.evaluations, objective.calls)
            for i in range(dimension):
                assert_true(abs(result.candidate[i] - Float64(i + 1)) < 1e-5)
                assert_equal(initial[i], -3.0)
            var copy = result.copy()
            copy.candidate[0] = 99
            assert_true(result.candidate[0] != 99)


@fieldwise_init
struct Rosenbrock(DifferentiableObjective):
    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        var residual = x[1] - x[0] * x[0]
        var offset = 1 - x[0]
        var gradient: List[Float64] = [
            -400 * x[0] * residual - 2 * offset,
            200 * residual,
        ]
        return 100 * residual * residual + offset * offset, gradient^


def test_rosenbrock() raises:
    var objective = Rosenbrock()
    var initial: List[Float64] = [-1.2, 1]
    var result = lbfgs(objective, initial, max_iterations=500)
    assert_equal(result.termination, "converged")
    assert_true(result.score < 1e-12)
    assert_true(abs(result.candidate[0] - 1) < 1e-5)
    assert_true(abs(result.candidate[1] - 1) < 1e-5)


def test_two_loop_against_dense_inverse_bfgs() raises:
    # Independent full matrix H <- (I-rho*s*y') H (I-rho*y*s') + rho*s*s'.
    var history = List[_LBFGSPair]()
    var s0: List[Float64] = [1, 2]
    var y0: List[Float64] = [3, 5]
    var s1: List[Float64] = [-1, 1]
    var y1: List[Float64] = [-2, 3]
    history.append(_LBFGSPair(s0^, y0^, 1.0 / 13, 13.0 / 34))
    history.append(_LBFGSPair(s1^, y1^, 1.0 / 5, 5.0 / 13))
    var h: List[Float64] = [5.0 / 13, 0, 0, 5.0 / 13]
    for pair in history:
        var left = List[Float64](length=4, fill=0)
        var right = List[Float64](length=4, fill=0)
        for i in range(2):
            for j in range(2):
                var identity = Float64(0)
                if i == j:
                    identity = 1
                left[2 * i + j] = identity - pair.rho * pair.s[i] * pair.y[j]
                right[2 * i + j] = identity - pair.rho * pair.y[i] * pair.s[j]
        var updated = List[Float64](length=4, fill=0)
        for i in range(2):
            for j in range(2):
                updated[2 * i + j] = pair.rho * pair.s[i] * pair.s[j]
                for k in range(2):
                    for l in range(2):
                        updated[2 * i + j] += (
                            left[2 * i + k] * h[2 * k + l] * right[2 * l + j]
                        )
        h = updated^
    var g: List[Float64] = [2, -3]
    var direction = _lbfgs_direction(g, history)
    for i in range(2):
        assert_true(
            abs(direction[i] + h[2 * i] * g[0] + h[2 * i + 1] * g[1]) < 1e-12
        )


@fieldwise_init
struct Special(DifferentiableObjective):
    var mode: Int
    var calls: Int

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        self.calls += 1
        var gradient: List[Float64] = [1]
        if (
            self.mode == 0
        ):  # Unbounded linear function cannot satisfy curvature.
            return x[0], gradient^
        if self.mode == 1:
            gradient.clear()
            return 0.0, gradient^
        if self.mode == 2:
            raise Error("callback failure")
        if self.mode == 3 or (self.mode == 4 and x[0] <= 0):
            return Float64("inf"), gradient^
        if self.mode == 5:
            gradient[0] = Float64("nan")
            return 0.0, gradient^
        if self.mode == 6:
            gradient[0] = 1e308
            return 0.0, gradient^
        if self.mode == 7:  # Inconsistent gradient, no Armijo improvement.
            return 1.0, gradient^
        # Finite-domain quadratic; first full step leaves the domain.
        gradient[0] = 4 * (x[0] - 0.25)
        return 2 * (x[0] - 0.25) ** 2, gradient^


def test_statuses_and_budgets() raises:
    var initial: List[Float64] = [2]
    var quadratic = Quadratic(0)
    var result = lbfgs(quadratic, initial, max_iterations=0)
    assert_equal(result.termination, "iteration_budget")
    assert_equal(result.evaluations, 1)
    result = lbfgs(quadratic, initial, max_evaluations=1)
    assert_equal(result.termination, "evaluation_budget")
    var optimum: List[Float64] = [1]
    result = lbfgs(quadratic, optimum, max_iterations=0, max_evaluations=1)
    assert_equal(result.termination, "converged")
    for mode in range(8):
        var objective = Special(mode, 0)
        if mode == 1 or mode == 2:
            with assert_raises():
                _ = lbfgs(objective, initial)
            continue
        result = lbfgs(objective, initial, max_line_search=5)
        assert_equal(result.evaluations, objective.calls)
        if mode == 0 or mode == 7:
            assert_equal(result.termination, "line_search_failed")
            assert_equal(result.iterations, 0)
            assert_equal(result.candidate[0], 2.0)
        elif mode == 3 or mode == 5:
            assert_equal(result.termination, "non_finite_initial")
        elif mode == 6:
            assert_equal(result.termination, "numerical_error")
        else:
            assert_equal(result.termination, "converged")
            assert_true(abs(result.candidate[0] - 0.25) < 1e-6)
    var linear = Special(0, 0)
    result = lbfgs(linear, initial, max_evaluations=3)
    assert_equal(result.termination, "evaluation_budget")
    assert_equal(result.evaluations, 3)
    assert_equal(result.candidate[0], 2.0)
    result = lbfgs(linear, initial, max_step=1e-300)
    assert_equal(result.termination, "stalled")
    result = lbfgs(linear, initial, max_step=1)
    assert_equal(result.termination, "line_search_failed")


def test_invalid_inputs_before_callback() raises:
    var objective = Quadratic(0)
    var initial: List[Float64] = [1]
    with assert_raises():
        _ = lbfgs(objective, List[Float64]())
    for invalid in [Float64("nan"), Float64("inf")]:
        var bad: List[Float64] = [invalid]
        with assert_raises():
            _ = lbfgs(objective, bad)
        with assert_raises():
            _ = lbfgs(objective, initial, gradient_tolerance=invalid)
        with assert_raises():
            _ = lbfgs(objective, initial, c1=invalid)
        with assert_raises():
            _ = lbfgs(objective, initial, c2=invalid)
        with assert_raises():
            _ = lbfgs(objective, initial, max_step=invalid)
    with assert_raises():
        _ = lbfgs(objective, initial, history_size=0)
    with assert_raises():
        _ = lbfgs(objective, initial, max_iterations=-1)
    with assert_raises():
        _ = lbfgs(objective, initial, max_evaluations=0)
    with assert_raises():
        _ = lbfgs(objective, initial, max_line_search=0)
    with assert_raises():
        _ = lbfgs(objective, initial, gradient_tolerance=-1)
    with assert_raises():
        _ = lbfgs(objective, initial, c1=0)
    with assert_raises():
        _ = lbfgs(objective, initial, c1=0.9, c2=0.1)
    with assert_raises():
        _ = lbfgs(objective, initial, c2=1)
    with assert_raises():
        _ = lbfgs(objective, initial, max_step=0)
    assert_equal(objective.calls, 0)


@fieldwise_init
struct ScaledQuadratic(DifferentiableObjective):
    var weight: Float64
    var points: List[Float64]

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        self.points.append(x[0])
        var gradient: List[Float64] = [self.weight * x[0]]
        return 0.5 * self.weight * x[0] * x[0], gradient^


def test_wolfe_expansion_and_bisection() raises:
    for weight in [Float64(0.01), Float64(100)]:
        var objective = ScaledQuadratic(weight, List[Float64]())
        var initial: List[Float64] = [1]
        var result = lbfgs(objective, initial, max_iterations=1, c2=0.1)
        assert_equal(result.iterations, 1)
        assert_true(result.evaluations > 2)
        var direction = -weight
        var step = (result.candidate[0] - 1) / direction
        var initial_slope = weight * direction
        assert_true(result.score <= 0.5 * weight + 1e-4 * step * initial_slope)
        assert_true(
            abs(result.gradient[0] * direction) <= 0.1 * abs(initial_slope)
        )
        if weight < 1:
            assert_true(step > 1)
        else:
            assert_true(step < 1)


@fieldwise_init
struct BadTrial(DifferentiableObjective):
    var mode: Int
    var calls: Int

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        self.calls += 1
        var gradient: List[Float64] = [x[0]]
        if self.calls > 1:
            if self.mode == 0:
                gradient.clear()
            elif self.mode == 1:
                raise Error("trial exception")
            else:
                gradient[0] = Float64("nan")
        return 0.5 * x[0] * x[0], gradient^


def test_trial_errors_and_nonfinite_gradient() raises:
    var initial: List[Float64] = [1]
    for mode in range(2):
        var objective = BadTrial(mode, 0)
        with assert_raises():
            _ = lbfgs(objective, initial)
        assert_equal(objective.calls, 2)
    var objective = BadTrial(2, 0)
    var result = lbfgs(objective, initial, max_line_search=3)
    assert_equal(result.termination, "line_search_failed")
    assert_equal(result.candidate[0], 1.0)
    assert_equal(result.gradient[0], 1.0)
    assert_equal(result.evaluations, 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
