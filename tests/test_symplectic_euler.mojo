from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf
from datastructures import SeparableStepper, StepError


def drift(p: List[Float64], mut dq: List[Float64]):
    for i in range(len(p)):
        dq[i] = p[i]


def kick(q: List[Float64], mut dp: List[Float64]):
    for i in range(len(q)):
        dp[i] = -q[i]


def test_two_phases_and_ownership() raises:
    var x: List[Float64] = [1, 2]
    var v: List[Float64] = [2, 4]
    var a = SeparableStepper(2, x, v)
    var original = a.copy()
    x[0] = -1
    v[1] = 7
    assert_equal(a.symplectic_euler(drift, kick, 0.5), 2)
    assert_equal(len(a), 2)
    assert_equal(a.time(), 2.5)
    assert_equal(original.time(), 2.0)
    for i in range(2):
        var unit = Float64(i + 1)
        assert_equal(a.position()[i], 2 * unit)
        assert_equal(a.momentum()[i], unit)
        assert_equal(original.position()[i], unit)
        assert_equal(original.momentum()[i], 2 * unit)
    _ = a.symplectic_euler(drift, kick, -0.5)
    assert_equal(a.position()[0], 1.5)
    assert_equal(a.momentum()[0], 1.75)


def test_quadratic_invariant_and_energy() raises:
    var x: List[Float64] = [1]
    var v: List[Float64] = [0]
    var h = Float64(0.125)
    var a = SeparableStepper(0, x, v)
    for _ in range(16384):
        _ = a.symplectic_euler(drift, kick, h)
        var q = a.position()[0]
        var p = a.momentum()[0]
        var e = q * q + p * p
        assert_true(abs(e - 1) < 0.067)
        assert_true(abs(e + h * p * q - 1) < 2e-12)


def test_rejection_is_atomic() raises:
    var x: List[Float64] = [1]
    var empty = List[Float64]()
    with assert_raises(error=StepError.empty_state()):
        _ = SeparableStepper(0, empty, empty)
    with assert_raises(error=StepError.dimension_mismatch()):
        _ = SeparableStepper(0, x, empty)
    with assert_raises(error=StepError.nonfinite_input()):
        _ = SeparableStepper(inf[.float64](), x, x)
    var a = SeparableStepper(1, x, x)

    def bad(v: List[Float64], mut outbuf: List[Float64]):
        outbuf.clear()

    with assert_raises(error=StepError.invalid_step()):
        _ = a.symplectic_euler(bad, bad, 0)
    with assert_raises(error=StepError.invalid_derivative(1)):
        _ = a.symplectic_euler(bad, kick, 1)
    with assert_raises(error=StepError.invalid_derivative(2)):
        _ = a.symplectic_euler(drift, bad, 1)
    assert_equal(a.position()[0], 1.0)
    assert_equal(a.momentum()[0], 1.0)
    assert_equal(a.time(), 1.0)
    _ = a.symplectic_euler(drift, kick, 1)
    assert_equal(a.momentum()[0], -1.0)


def test_invalid_vector_lane_and_overflow() raises:
    var x = List[Float64](length=17, fill=1)
    var a = SeparableStepper[8](0, x, x)
    for k in range(17):

        def partial(p: List[Float64], mut v: List[Float64]) {k}:
            for i in range(len(p)):
                if i != k:
                    v[i] = p[i]

        with assert_raises(error=StepError.invalid_derivative(1)):
            _ = a.symplectic_euler(partial, kick, 0.25)

    def large(p: List[Float64], mut v: List[Float64]):
        for i in range(len(p)):
            v[i] = 1e308

    with assert_raises(error=StepError.arithmetic_failure()):
        _ = a.symplectic_euler(drift, large, 8)
    assert_equal(a.time(), 0.0)
    for i in range(len(a)):
        assert_equal(a.position()[i], 1.0)
        assert_equal(a.momentum()[i], 1.0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
