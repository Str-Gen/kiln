from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sin, inf
from datastructures import ExplicitStepper, StepError


def oscillator(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = y[1]
    dy[1] = -y[0]


def test_hand_steps_and_reverse() raises:
    var y: List[Float64] = [1, 0]
    for sign in [-1, 1]:
        var a = ExplicitStepper[2](0, y)
        var times = List[Float64]()
        var trace = List[Float64]()

        def f(
            t: Float64, v: List[Float64], mut dy: List[Float64]
        ) {mut times, mut trace}:
            times.append(t)
            trace.append(v[0])
            trace.append(v[1])
            oscillator(t, v, dy)

        var h = Float64(sign) * 0.25
        assert_equal(a.modified_midpoint(f, 2 * h, 2), 3)
        var expected: List[Float64] = [0, h, 2 * h]
        var xy: List[Float64] = [1, 0, 1, -h, 0.875, -2 * h]
        assert_equal(times, expected)
        assert_equal(trace, xy)
        assert_equal(a.state()[0], Float64(0.875))
        assert_equal(a.state()[1], -1.9375 * h)


def test_convergence_and_scalar_equivalence() raises:
    var y: List[Float64] = [1, 0]
    var old = Float64(1)
    for count in [1, 2, 4, 8, 16, 32, 64]:
        var a = ExplicitStepper(0, y)
        _ = a.modified_midpoint(oscillator, 0.5, count)
        var err = abs(a.state()[1] + sin(Float64(0.5)))
        if count > 2:
            assert_true(err < old / 3)
        old = err

    def gain(t: Float64, v: List[Float64], mut dy: List[Float64]):
        for i in range(len(v)):
            dy[i] = v[i] + t

    var v = List[Float64](length=35, fill=0)
    for i in range(len(v)):
        v[i] = Float64(i)
    for k in [1, 3, 7, 8]:
        var ref_step = ExplicitStepper(0, v)
        _ = ref_step.modified_midpoint(gain, -0.5, k)
        comptime for j in range(1, 5):
            comptime w = 1 << j
            var b = ExplicitStepper[w](0, v)
            _ = b.modified_midpoint(gain, -0.5, k)
            for i in range(len(v)):
                assert_equal(b.state()[i], ref_step.state()[i])


def test_bounds_and_last_stage() raises:
    var y: List[Float64] = [1, 0]
    var a = ExplicitStepper(0, y)
    for n in [-1, 0, 65536]:
        with assert_raises(error=StepError.invalid_budget()):
            _ = a.modified_midpoint(oscillator, 1, n)
    with assert_raises(error=StepError.no_progress()):
        _ = a.modified_midpoint(oscillator, bitcast[.float64](UInt64(1)), 3)

    def invalid(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = 0
        dy[1] = inf[.float64]() if t == 1 else 0

    with assert_raises(error=StepError.invalid_derivative(4)):
        _ = a.modified_midpoint(invalid, 1, 3)
    assert_equal(a.time(), Float64(0))
    assert_equal(a.state()[0], Float64(1))


def test_smoothed_extreme_values() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var initial: List[Float64] = [tiny, 1e308, 0]
    var a = ExplicitStepper[2](0, initial)

    def fixed(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = 0
        dy[1] = 0
        dy[2] = 1e308

    _ = a.modified_midpoint(fixed, tiny, 1)
    assert_equal(a.state()[0], tiny)
    assert_equal(a.state()[1], Float64(1e308))
    assert_equal(a.state()[2], tiny * 1e308)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
