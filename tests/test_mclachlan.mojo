from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sin, cos, nan
from datastructures import SeparableStepper, StepError


def drift(p: List[Float64], mut dq: List[Float64]):
    for i in range(len(p)):
        dq[i] = p[i]


def kick(q: List[Float64], mut dp: List[Float64]):
    for i in range(len(q)):
        dp[i] = -q[i]


def test_fourth_order_oscillator() raises:
    var x: List[Float64] = [1]
    var v: List[Float64] = [0]
    var previous = Float64(0)
    for n in [2, 4, 8, 16]:
        var a = SeparableStepper(0, x, v)
        for _ in range(n):
            assert_equal(a.mclachlan(drift, kick, 1 / Float64(n)), 11)
        var err = abs(a.position()[0] - cos(Float64(1))) + abs(
            a.momentum()[0] + sin(Float64(1))
        )
        if previous:
            assert_true(previous > 14 * err and previous < 18 * err)
        previous = err
    assert_true(previous < 1e-8)


def test_reverse_nonlinear_pendulum() raises:
    var x: List[Float64] = [0.75]
    var v: List[Float64] = [0.2]
    var a = SeparableStepper(0, x, v)

    def pendulum(q: List[Float64], mut dp: List[Float64]):
        dp[0] = -sin(q[0])

    for h in [Float64(0.0625), Float64(-0.0625)]:
        for _ in range(256):
            _ = a.mclachlan(drift, pendulum, h)
    assert_equal(a.time(), 0.0)
    assert_true(abs(a.position()[0] - x[0]) < 1e-12)
    assert_true(abs(a.momentum()[0] - v[0]) < 1e-12)


def test_every_phase_must_write_a_valid_rate() raises:
    var x: List[Float64] = [1]
    var a = SeparableStepper(0, x, x)
    for k in range(1, 12):
        var drifts = 0
        var kicks = 0

        def velocity(v: List[Float64], mut dst: List[Float64]) {mut drifts, k}:
            drifts += 1
            if 2 * drifts - 1 != k:
                dst[0] = v[0]
            else:
                dst[0] = nan[.float64]()

        def force(q: List[Float64], mut dst: List[Float64]) {mut kicks, k}:
            kicks += 1
            if 2 * kicks != k:
                dst[0] = q[0]

        with assert_raises(error=StepError.invalid_derivative(k)):
            _ = a.mclachlan(velocity, force, 0.5)
        assert_equal(drifts + kicks, k)
        assert_equal(a.time(), 0.0)
        assert_equal(a.position()[0], 1.0)
        assert_equal(a.momentum()[0], 1.0)


def _width[w: Int]() raises:
    for n in [1, 2, 7, 8, 9, 16, 19, 33]:
        var x = List[Float64](capacity=n)
        for i in range(n):
            x.append(Float64(i) / 31)
        var a = SeparableStepper[1](0, x, x)
        var b = SeparableStepper[w](0, x, x)
        for _ in range(7):
            _ = a.mclachlan(drift, kick, 0.3)
            _ = b.mclachlan(drift, kick, 0.3)
            _ = a.symplectic_euler(drift, kick, 0.01)
            _ = b.symplectic_euler(drift, kick, 0.01)
            for i in range(n):
                assert_equal(a.position()[i], b.position()[i])
                assert_equal(a.momentum()[i], b.momentum()[i])


def test_simd_tails() raises:
    comptime for w in [2, 4, 8, 16]:
        _width[w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
