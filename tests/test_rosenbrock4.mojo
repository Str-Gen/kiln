from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import exp, inf, sin, cos
from datastructures import StiffStepper, StepError


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -2 * y[i] + t


def matrix(t: Float64, y: List[Float64], mut j: List[Float64]):
    for k in range(len(j)):
        j[k] = -2 if k % (len(y) + 1) == 0 else 0


def jac(
    t: Float64, y: List[Float64], mut j: List[Float64], mut ft: List[Float64]
):
    matrix(t, y, j)
    for i in range(len(ft)):
        ft[i] = 1


def test_fourth_order_forced_decay_and_estimate() raises:
    var initial: List[Float64] = [1]
    var exact = 1.25 * exp(Float64(-2)) + 0.25
    var prev = Float64(0)
    var previous_estimate = Float64(0)
    for n in [8, 16, 32, 64]:
        var a = StiffStepper(0, initial)
        with assert_raises(error=StepError.no_trial()):
            _ = a.estimate()
        for _ in range(n):
            assert_equal(a.rosenbrock4(decay, jac, 1 / Float64(n)), 6)
        var err = abs(a.state()[0] - exact)
        var estimate = abs(a.estimate()[0])
        if n > 8:
            assert_true(prev > 13 * err and prev < 19 * err)
            assert_true(
                previous_estimate > 12 * estimate
                and previous_estimate < 22 * estimate
            )
        prev = err
        previous_estimate = estimate
        assert_equal(a.error_ratio(0.125, 0), estimate * 8)
        with assert_raises(error=StepError.invalid_tolerance()):
            _ = a.error_ratio(0, 0)
        _ = a.implicit_euler(decay, matrix, 0.5)
        with assert_raises(error=StepError.no_trial()):
            _ = a.estimate()


def test_stiff_stability_and_tiny_step() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(0, initial)

    def rapid(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = -1e8 * y[0]

    def j(
        t: Float64,
        y: List[Float64],
        mut a: List[Float64],
        mut ft: List[Float64],
    ):
        a[0] = -1e8
        ft[0] = 0

    _ = a.rosenbrock4(rapid, j, 1)
    assert_true(abs(a.state()[0]) < 1e-5)
    var tiny = StiffStepper(0, initial)
    _ = tiny.rosenbrock4(decay, jac, 1e-309)
    assert_equal(tiny.state()[0], 1.0)
    assert_true(tiny.time() > 0)


def test_stage_failures_and_singular_jacobian() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(1, initial)

    def singular(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        j[0] = 4
        ft[0] = 0

    def missing(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        j[0] = 0

    with assert_raises(error=StepError.linear_failure()):
        _ = a.rosenbrock4(decay, singular, 1)
    with assert_raises(error=StepError.invalid_jacobian()):
        _ = a.rosenbrock4(decay, missing, 1)
    with assert_raises(error=StepError.no_progress()):
        _ = a.rosenbrock4(decay, jac, 1e-30)
    for k in range(1, 7):
        var calls = 0

        def bad(
            t: Float64, y: List[Float64], mut dy: List[Float64]
        ) {k, mut calls}:
            calls += 1
            if calls == k:
                dy.clear()
            else:
                dy[0] = 1

        with assert_raises(error=StepError.invalid_derivative(k)):
            _ = a.rosenbrock4(bad, jac, 0.25)
        assert_equal(calls, k)
        assert_equal(a.time(), 1.0)
        assert_equal(a.state()[0], 1.0)
    _ = a.rosenbrock4(decay, jac, -0.5)
    assert_equal(a.time(), 0.5)
    with assert_raises(error=StepError.invalid_step()):
        _ = a.rosenbrock4(decay, jac, inf[.float64]())
    with assert_raises(error=StepError.no_trial()):
        _ = a.estimate()


def _width[w: Int]() raises:
    for n in [1, 2, 7, 8, 9, 16, 19, 33]:
        var x = List[Float64](capacity=n)
        for i in range(n):
            x.append(Float64(i) / 31)
        var a = StiffStepper[1](0, x)
        var b = StiffStepper[w](0, x)
        _ = a.implicit_euler(decay, matrix, 0.1)
        _ = b.implicit_euler(decay, matrix, 0.1)
        var previous = List[Float64](capacity=n)
        for i in range(n):
            assert_equal(a.state()[i], b.state()[i])
            previous.append(a.state()[i])
        _ = a.rosenbrock4(decay, jac, 0.1)
        _ = b.rosenbrock4(decay, jac, 0.1)
        var ratio = Float64(0)
        for i in range(n):
            assert_equal(a.state()[i], b.state()[i])
            assert_equal(a.estimate()[i], b.estimate()[i])
            ratio = max(
                ratio,
                abs(b.estimate()[i])
                / (1e-8 + 1e-6 * max(abs(previous[i]), abs(b.state()[i]))),
            )
        assert_true(
            abs(ratio - b.error_ratio(1e-8, 1e-6)) < 1e-12 * max(1.0, ratio)
        )


def test_simd_tails_and_scale() raises:
    comptime for w in [2, 4, 8, 16]:
        _width[w]()


def test_dense_coupling_and_time_as_an_extra_coordinate() raises:
    # y' = -y + R y + b(t) with R a quarter turn. Choose b so
    # (cos(t) + t, sin(t) - t) is an exact solution.
    var start: List[Float64] = [1, 0]
    var augmented: List[Float64] = [1, 0, 0]
    var a = StiffStepper(0, start)
    var b = StiffStepper(0, augmented)

    def f(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = -y[0] - y[1] + cos(t) + 1
        dy[1] = y[0] - y[1] + sin(t) - 2 * t - 1

    def j(
        t: Float64,
        y: List[Float64],
        mut m: List[Float64],
        mut dt: List[Float64],
    ):
        m[0] = -1
        m[1] = -1
        m[2] = 1
        m[3] = -1
        dt[0] = -sin(t)
        dt[1] = cos(t) - 2

    def extended(t: Float64, y: List[Float64], mut dy: List[Float64]):
        f(y[2], y, dy)
        dy[2] = 1

    def full(
        t: Float64,
        y: List[Float64],
        mut m: List[Float64],
        mut dt: List[Float64],
    ):
        m[0] = -1
        m[1] = -1
        m[2] = -sin(y[2])
        m[3] = 1
        m[4] = -1
        m[5] = cos(y[2]) - 2
        for i in range(3):
            m[6 + i] = 0
            dt[i] = 0

    for _ in range(64):
        _ = a.rosenbrock4(f, j, 1.0 / 64)
        _ = b.rosenbrock4(extended, full, 1.0 / 64)
        for i in range(2):
            assert_true(abs(a.state()[i] - b.state()[i]) < 1e-13)
            assert_true(abs(a.estimate()[i] - b.estimate()[i]) < 1e-13)
    assert_true(abs(a.state()[0] - cos(Float64(1)) - 1) < 1e-9)
    assert_true(abs(a.state()[1] - sin(Float64(1)) + 1) < 1e-9)


def test_partial_time_shape_and_copy() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(0, initial)
    _ = a.rosenbrock4(decay, jac, 0.125)
    var previous = a.copy()

    def bad(
        t: Float64,
        y: List[Float64],
        mut m: List[Float64],
        mut dt: List[Float64],
    ):
        m[0] = -2
        dt.clear()

    with assert_raises(error=StepError.invalid_jacobian()):
        _ = a.rosenbrock4(decay, bad, 0.125)
    assert_equal(a.time(), previous.time())
    assert_equal(a.state()[0], previous.state()[0])
    _ = a.rosenbrock4(decay, jac, 0.125)
    assert_equal(previous.time(), 0.125)
    assert_true(abs(previous.estimate()[0]) > 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
