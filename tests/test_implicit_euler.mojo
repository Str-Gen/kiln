from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, inf
from datastructures import StiffStepper, StepError


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = -1000 * y[0] + t


def diagonal(t: Float64, y: List[Float64], mut j: List[Float64]):
    j[0] = -1000


def test_stiff_target_time_and_one_factor() raises:
    var initial: List[Float64] = [5]
    var a = StiffStepper(1, initial)
    var expected = Float64(5)
    var calls = 0
    var last = Float64(0)

    def jac(
        t: Float64, y: List[Float64], mut j: List[Float64]
    ) {mut calls, mut last}:
        last = t
        calls += 1
        j[0] = -1000

    for i in range(10):
        assert_equal(a.implicit_euler(decay, jac, 0.5), 1)
        var t = 1 + 0.5 * Float64(i + 1)
        expected = (expected + 0.5 * t) / 501
        assert_equal(a.time(), t)
        assert_equal(last, t)
        assert_equal(calls, i + 1)
        assert_true(abs(a.state()[0] - expected) < 2e-15)
    assert_equal(initial[0], 5.0)


def test_pivot_and_coupling() raises:
    var initial: List[Float64] = [1, 2]
    var a = StiffStepper(0, initial)

    def coupled(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = y[0] + 2 * y[1]
        dy[1] = y[0] - y[1]

    def jac(t: Float64, y: List[Float64], mut j: List[Float64]):
        j[0] = 1
        j[1] = 2
        j[2] = 1
        j[3] = -1

    assert_equal(a.implicit_euler(coupled, jac, 1), 1)
    assert_equal(a.state()[0], -3.0)
    assert_equal(a.state()[1], -0.5)


def test_frozen_jacobian_and_iteration_limit() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(0, initial)
    var calls = 0

    def nonlinear(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = -y[0] * y[0]

    def jac(t: Float64, y: List[Float64], mut j: List[Float64]) {mut calls}:
        j[0] = -2 * y[0]
        calls += 1

    with assert_raises(error=StepError.nonconvergence()):
        _ = a.implicit_euler(nonlinear, jac, 0.25, max_iterations=1)
    assert_equal(calls, 1)
    assert_equal(a.time(), 0.0)
    assert_equal(a.state()[0], 1.0)
    var n = a.implicit_euler(
        nonlinear, jac, 0.25, absolute_tolerance=1e-14, relative_tolerance=0
    )
    assert_true(n > 1 and n <= 16)
    assert_equal(calls, 2)
    assert_true(abs(a.state()[0] - 2 * (sqrt(Float64(2)) - 1)) < 1e-14)


def test_invalid_inputs_and_rollback() raises:
    var initial: List[Float64] = [1]
    var a = StiffStepper(0, initial)

    def singular(t: Float64, y: List[Float64], mut j: List[Float64]):
        j[0] = 1

    def omit(t: Float64, y: List[Float64], mut j: List[Float64]):
        pass

    def oversize(t: Float64, y: List[Float64], mut j: List[Float64]):
        j.append(inf[.float64]())

    with assert_raises(error=StepError.invalid_budget()):
        _ = a.implicit_euler(decay, diagonal, 1, max_iterations=0)
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = a.implicit_euler(
            decay, diagonal, 1, absolute_tolerance=0, relative_tolerance=0
        )
    with assert_raises(error=StepError.invalid_step()):
        _ = a.implicit_euler(decay, diagonal, 0)
    with assert_raises(error=StepError.linear_failure()):
        _ = a.implicit_euler(decay, singular, 1)
    with assert_raises(error=StepError.invalid_jacobian()):
        _ = a.implicit_euler(decay, omit, 1)
    with assert_raises(error=StepError.invalid_jacobian()):
        _ = a.implicit_euler(decay, oversize, 1)
    with assert_raises(error=StepError.invalid_derivative(1)):
        _ = a.implicit_euler(omit, diagonal, 1)
    assert_equal(a.time(), 0.0)
    assert_equal(a.state()[0], 1.0)
    _ = a.implicit_euler(decay, diagonal, -0.25)
    assert_true(abs(a.state()[0] - (1 + 0.0625) / (-249.0)) < 1e-14)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
