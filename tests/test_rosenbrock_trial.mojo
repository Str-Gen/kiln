"""Rosenbrock trial lifetime, stage equations and accepted-state ownership."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import bitcast
from datastructures import StiffStepper, StepError, LUFactorization, MatrixView
from rosenbrock_model import decay, jac, solution, zero_jac


def test_six_stages_and_commit() raises:
    var x: List[Float64] = [1, -2, 3]
    var h = Float64(1) / 256
    var a = StiffStepper(0, x)
    with assert_raises(error=StepError.no_trial()):
        a.accept()
    with assert_raises(error=StepError.no_trial()):
        _ = a.trial_state()
    assert_equal(a.rosenbrock_trial(decay, jac, h), 6)
    assert_equal(a.time(), 0.0)
    assert_equal(a.trial_time(), h)
    for i in range(3):
        var rate = Float64(i + 1)
        var g1 = (h / 4) * (-rate * x[i] + h / 4) / (1 + h * rate / 4)
        assert_true(abs(a.stage(1)[i] - g1) < 1e-16)
        assert_equal(a.stage(6)[i], a.estimate()[i])
        assert_true(abs(a.trial_state()[i] - solution(i, x[i], h)) < 1e-11)
        assert_equal(a.state()[i], x[i])
    for k in [0, -1, 7, Int.max]:
        with assert_raises(error=StepError.index_out_of_bounds()):
            _ = a.stage(k)
    var fixed = StiffStepper(0, x)
    _ = fixed.rosenbrock4(decay, jac, h)
    var before = a.error_ratio(1e-9, 1e-8)
    a.accept()
    assert_equal(a.time(), h)
    assert_equal(a.error_ratio(1e-9, 1e-8), before)
    for i in range(3):
        assert_equal(a.state()[i], fixed.state()[i])
        for k in range(1, 7):
            assert_equal(a.stage(k)[i], fixed.stage(k)[i])
    with assert_raises(error=StepError.no_trial()):
        _ = a.trial_time()
    with assert_raises(error=StepError.no_trial()):
        a.accept()


def test_replacement_copy_and_discard() raises:
    var x: List[Float64] = [2]
    var a = StiffStepper(1, x)
    _ = a.rosenbrock_trial(decay, jac, 0.5)
    var b = a.copy()
    _ = a.rosenbrock_trial(decay, jac, -0.125)
    assert_equal(a.time(), 1.0)
    assert_equal(a.state()[0], 2.0)
    assert_equal(a.trial_time(), 0.875)
    b.accept()
    assert_equal(b.time(), 1.5)
    a.discard()
    with assert_raises(error=StepError.no_trial()):
        a.discard()
    with assert_raises(error=StepError.no_trial()):
        _ = a.estimate()
    with assert_raises(error=StepError.no_trial()):
        _ = a.stage(1)
    assert_equal(a.time(), 1.0)
    assert_equal(a.state()[0], 2.0)
    _ = a.rosenbrock_trial(decay, jac, -0.125)
    a.accept()
    assert_equal(a.time(), 0.875)


def test_failure_invalidates_only_trial() raises:
    var x: List[Float64] = [1]
    var a = StiffStepper(0, x)
    _ = a.rosenbrock_trial(decay, jac, 0.125)
    with assert_raises(error=StepError.invalid_step()):
        _ = a.rosenbrock_trial(decay, jac, 0)
    with assert_raises(error=StepError.no_trial()):
        a.accept()

    def singular(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        j[0] = 4
        ft[0] = 0

    with assert_raises(error=StepError.linear_failure()):
        _ = a.rosenbrock_trial(decay, singular, 1)
    for failure in range(1, 7):
        var calls = 0

        def bad(
            t: Float64, y: List[Float64], mut dy: List[Float64]
        ) {mut calls, failure}:
            calls += 1
            if calls == failure:
                dy.clear()
            else:
                decay(t, y, dy)

        _ = a.rosenbrock_trial(decay, jac, 0.01)
        with assert_raises(error=StepError.invalid_derivative(failure)):
            _ = a.rosenbrock_trial(bad, jac, 0.01)
        assert_equal(calls, failure)
        with assert_raises(error=StepError.no_trial()):
            _ = a.stage(6)
        with assert_raises(error=StepError.no_trial()):
            a.accept()
        assert_equal(a.state()[0], 1.0)
        assert_equal(a.time(), 0.0)
    _ = a.rosenbrock_trial(decay, jac, 0.01)
    a.accept()
    assert_equal(a.time(), 0.01)


def test_constant_velocity_stage_equations() raises:
    var clock: List[Float64] = [0]
    var a = StiffStepper(0, clock)

    def advance(t: Float64, y: List[Float64], mut dy: List[Float64]):
        dy[0] = 1

    for h in [Float64(0.5), Float64(-0.25)]:
        _ = a.rosenbrock_trial(advance, zero_jac, h)
        var d: List[Float64] = [0.25, -0.1043, 0.1035, -0.0362, 0, 0]
        for k in range(1, 7):
            assert_true(abs(a.stage(k)[0] - d[k - 1] * h) < 5e-14)
        assert_true(abs(a.trial_state()[0] - h) < 1e-14)
        a.discard()


def test_all_widths_and_implicit_replacement() raises:
    for n in [1, 3, 7, 8, 15, 16, 17, 33]:
        var x = List[Float64](length=n, fill=1)
        var a = StiffStepper(0, x)
        _ = a.rosenbrock4(decay, jac, 0.01)
        comptime for w in [1, 2, 4, 8, 16]:
            var b = StiffStepper[w](0, x)
            _ = b.rosenbrock_trial(decay, jac, 0.01)
            for i in range(n):
                assert_equal(a.state()[i], b.trial_state()[i])
                for k in range(1, 7):
                    assert_equal(a.stage(k)[i], b.stage(k)[i])

    def matrix(t: Float64, y: List[Float64], mut j: List[Float64]):
        j[0] = -1

    def missing(
        t: Float64,
        y: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        ft.clear()

    var data: List[Float64] = [1]
    var solver = StiffStepper(0, data)
    _ = solver.rosenbrock_trial(decay, jac, 0.01)
    with assert_raises(error=StepError.invalid_jacobian()):
        _ = solver.rosenbrock_trial(decay, missing, 0.01)
    with assert_raises(error=StepError.no_trial()):
        solver.accept()
    _ = solver.rosenbrock_trial(decay, jac, 0.01)
    _ = solver.implicit_euler(decay, matrix, 0.125)
    with assert_raises(error=StepError.no_trial()):
        solver.accept()
    with assert_raises(error=StepError.no_trial()):
        _ = solver.estimate()
    assert_equal(solver.time(), 0.125)


def test_repeated_pivots_and_reused_workspaces() raises:
    def system(t: Float64, x: List[Float64], mut dx: List[Float64]):
        dx[0] = x[1]
        dx[1] = 8 * x[0] + x[1]

    def matrix(t: Float64, x: List[Float64], mut j: List[Float64]):
        j[0] = 0
        j[1] = 1
        j[2] = 8
        j[3] = 1

    def coupled(
        t: Float64,
        x: List[Float64],
        mut j: List[Float64],
        mut ft: List[Float64],
    ):
        matrix(t, x, j)
        ft[0] = 0
        ft[1] = 0

    var x: List[Float64] = [1, 2]
    var a = StiffStepper[4](0, x)
    for _ in range(8):
        _ = a.rosenbrock_trial(system, coupled, 1)
        # Row two pivots first. The exact solve has
        # g0 - g1/4 = 1/2 and -2*g0 + 3*g1/4 = 5/2.
        assert_equal(a.stage(1)[0], Float64(4))
        assert_equal(a.stage(1)[1], Float64(14))
        a.discard()
        _ = a.rosenbrock_trial(decay, jac, 0.125)
        var clean = StiffStepper(0, x)
        _ = clean.rosenbrock4(decay, jac, 0.125)
        for i in range(2):
            assert_equal(a.trial_state()[i], clean.state()[i])
    # The same pivot in backward Euler solves M z = [1,2].
    _ = a.implicit_euler(system, matrix, 0.25)
    assert_equal(a.state()[0], Float64(5))
    assert_equal(a.state()[1], Float64(16))
    _ = a.rosenbrock_trial(system, coupled, 1)
    var copy = a.copy()
    a.discard()
    copy.accept()
    assert_equal(a.state()[0], Float64(5))
    assert_equal(copy.time(), Float64(1.25))


def test_banded_first_solve_against_full_lu() raises:
    for n in [7, 8, 17, 33]:
        for pivot in [False, True]:
            var j = List[Float64](length=n * n, fill=0)
            var force = List[Float64](length=n, fill=-0.0)
            var rhs = List[Float64](length=n, fill=0)
            var matrix = List[Float64](length=n * n, fill=0)
            for i in range(n):
                if i % 7 == 0:
                    force[i] = Float64(1 + i)
                rhs[i] = force[i] / 4
                j[i * n + i] = -4
                if i > 0:
                    j[i * n + i - 1] = 16 if pivot and i == 1 else 1
                if i + 1 < n:
                    j[i * n + i + 1] = 0.5
            for i in range(n * n):
                matrix[i] = -j[i] / 4
            for i in range(n):
                matrix[i * n + i] += 1
            var exact = LUFactorization(MatrixView(Span(matrix), n, n)).solve(
                rhs
            )

            def system(
                t: Float64, x: List[Float64], mut dx: List[Float64]
            ) {imm j, imm force, n}:
                for i in range(n):
                    dx[i] = force[i]
                    if t != 0:
                        for k in range(n):
                            dx[i] += j[i * n + k] * x[k]

            def jacobian(
                t: Float64,
                x: List[Float64],
                mut out_j: List[Float64],
                mut ft: List[Float64],
            ) {imm j, n}:
                for i in range(n * n):
                    out_j[i] = j[i]
                for i in range(n):
                    ft[i] = -0.0

            var zeros = List[Float64](length=n, fill=0)
            var a = StiffStepper[8](0, zeros)
            _ = a.rosenbrock_trial(system, jacobian, 1)
            for i in range(n):
                assert_equal(
                    bitcast[.uint64](a.stage(1)[i]), bitcast[.uint64](exact[i])
                )


def test_column_peak_overflow_and_retry() raises:
    var initial = List[Float64](length=17, fill=1)
    var a = StiffStepper[8](0, initial)
    for k in [0, 7, 8, 15, 16]:

        def jacobian(
            t: Float64,
            x: List[Float64],
            mut j: List[Float64],
            mut ft: List[Float64],
        ) {k}:
            zero_jac(t, x, j, ft)
            j[17 + k] = 1.7e308

        with assert_raises(error=StepError.linear_failure()):
            _ = a.rosenbrock_trial(decay, jacobian, 8)
        _ = a.rosenbrock_trial(decay, jac, 0.001)
        assert_equal(a.time(), 0.0)
        a.discard()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
