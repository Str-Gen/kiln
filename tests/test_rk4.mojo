from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import exp, nan
from datastructures import ExplicitStepper, StepError


def decay(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -y[i]


def test_stages_and_owned_state() raises:
    var initial: List[Float64] = [2]
    var a = ExplicitStepper(3, initial)
    var b = a.copy()
    initial[0] = 99
    var times = List[Float64]()
    var values = List[Float64]()

    def rhs(
        t: Float64, y: List[Float64], mut dy: List[Float64]
    ) {mut times, mut values}:
        times.append(t)
        values.append(y[0])
        dy[0] = t + y[0]

    assert_equal(a.rk4(rhs, 0.5), 4)
    var clock: List[Float64] = [3, 3.25, 3.25, 3.5]
    var states: List[Float64] = [2, 3.25, 3.625, 5.4375]
    assert_equal(times, clock)
    assert_equal(values, states)
    assert_equal(a.time(), Float64(3.5))
    assert_equal(b.state()[0], Float64(2))
    assert_true(
        abs(a.state()[0] - (Float64(2) + (5 + 13 + 13.75 + 8.9375) / 12))
        < 2e-15
    )


def test_halving_odd_and_reverse() raises:
    comptime for j in range(5):
        comptime w = 1 << j
        for sign in [1, -1]:
            var previous = Float64(1)
            for n in [4, 8, 16, 32]:
                var start = List[Float64](length=21, fill=2)
                var a = ExplicitStepper[w](0, start[1:20])
                for _ in range(n):
                    _ = a.rk4(decay, Float64(sign) / Float64(n))
                var error = abs(a.state()[0] - 2 * exp(Float64(-sign)))
                if n > 4:
                    assert_true(previous > 12 * error and previous < 20 * error)
                for x in a.state():
                    assert_equal(x, a.state()[0])
                previous = error


def test_rejected_stages_and_recovery() raises:
    var empty = List[Float64]()
    with assert_raises(error=StepError.empty_state()):
        _ = ExplicitStepper(0, empty)
    var y: List[Float64] = [1, 2]
    with assert_raises(error=StepError.nonfinite_input()):
        _ = ExplicitStepper(nan[.float64](), y)
    var a = ExplicitStepper(1, y)
    with assert_raises(error=StepError.invalid_step()):
        _ = a.rk4(decay, 0)
    with assert_raises(error=StepError.no_progress()):
        _ = a.rk4(decay, 1e-40)
    for skip in range(1, 5):
        var calls = 0

        def incomplete(
            t: Float64, v: List[Float64], mut dy: List[Float64]
        ) {mut calls, skip}:
            calls += 1
            dy[0] = 0
            if calls != skip:
                dy[1] = 0
            elif skip == 2:
                dy.clear()

        with assert_raises(error=StepError.invalid_derivative(skip)):
            _ = a.rk4(incomplete, 0.25)
        assert_equal(calls, skip)
        assert_equal(a.state()[1], Float64(2))
        assert_equal(a.time(), Float64(1))
    _ = a.rk4(decay, 0.25)
    assert_true(a.state()[1] < 2)


def test_overflow_and_tiny_step() raises:
    var y: List[Float64] = [1e308]

    def large(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = 1e308

    var a = ExplicitStepper(0, y)
    with assert_raises(error=StepError.arithmetic_failure()):
        _ = a.rk4(large, 2)
    assert_equal(a.state()[0], y[0])
    y[0] = 0
    var b = ExplicitStepper(0, y)
    var tiny = bitcast[.float64](UInt64(1))
    _ = b.rk4(large, tiny)
    assert_true(abs(b.state()[0] - tiny * 1e308) < 1e-30)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
