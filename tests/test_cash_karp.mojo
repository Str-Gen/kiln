from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import exp, inf
from datastructures import ExplicitStepper, StepError


def growth(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = y[i]


def test_fifth_and_fourth_polynomials() raises:
    for h in [Float64(0.5), Float64(-0.5)]:
        var y: List[Float64] = [0]
        var a = ExplicitStepper(0, y)
        var times = List[Float64]()

        def quartic(
            t: Float64, v: List[Float64], mut dy: List[Float64]
        ) {mut times}:
            times.append(t)
            dy[0] = t * t * t * t

        with assert_raises(error=StepError.no_trial()):
            _ = a.estimate()
        assert_equal(a.cash_karp(quartic, h), 6)
        var c: List[Float64] = [0, 0.2, 0.3, 0.6, 1, 0.875]
        var b: List[Float64] = [
            2825.0 / 27648,
            0,
            18575.0 / 48384,
            13525.0 / 55296,
            277.0 / 14336,
            0.25,
        ]
        var low = Float64(0)
        for i in range(6):
            var t = h * c[i]
            assert_equal(times[i], t)
            low += h * b[i] * t * t * t * t
        var high = h * h * h * h * h / 5
        assert_true(abs(a.state()[0] - high) < 2e-17)
        assert_true(abs(a.estimate()[0] - (high - low)) < 2e-17)
        assert_true(abs(a.estimate()[0]) > 1e-8)


def test_halving_estimates_and_tail() raises:
    var start = List[Float64](length=35, fill=1)
    var last = Float64(1)
    var local = Float64(1)
    for n in [2, 4, 8, 16]:
        var a = ExplicitStepper(0, start)
        var h = Float64(1) / Float64(n)
        _ = a.cash_karp(growth, h)
        var err = abs(a.state()[0] - exp(h))
        var d = abs(a.estimate()[0])
        if n > 2:
            assert_true(last > 40 * err and last < 120 * err)
            assert_true(local > 20 * d and local < 45 * d)
        last = err
        local = d
        comptime for j in range(1, 5):
            comptime w = 1 << j
            var b = ExplicitStepper[w](0, start)
            _ = b.cash_karp(growth, h)
            for i in range(len(start)):
                assert_equal(a.estimate()[i], b.estimate()[i])
                assert_equal(a.state()[i], b.state()[i])


def test_rejected_trial_invalidation_and_constant() raises:
    var y: List[Float64] = [1]
    var a = ExplicitStepper(0, y)

    def constant(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = 2

    _ = a.cash_karp(constant, 0.25)
    assert_equal(a.state()[0], Float64(1.5))
    assert_equal(a.estimate()[0], Float64(0))

    def bad(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = inf[.float64]() if t == 0.25 + 0.875 else 0

    with assert_raises(error=StepError.invalid_derivative(6)):
        _ = a.cash_karp(bad, 1)
    with assert_raises(error=StepError.no_trial()):
        _ = a.estimate()
    assert_equal(a.time(), Float64(0.25))
    assert_equal(a.state()[0], Float64(1.5))
    _ = a.cash_karp(growth, 0.25)
    _ = a.rk4(growth, 0.25)
    with assert_raises(error=StepError.no_trial()):
        _ = a.estimate()


def test_constant_extreme_rates_and_mixed_recovery() raises:
    for rate in [Float64(1e308), bitcast[.float64](UInt64(1))]:
        var y = List[Float64](length=19, fill=0)
        var a = ExplicitStepper[8](0, y)
        var h = Float64(0.25) if rate > 1 else Float64(1e308)

        def fixed(t: Float64, v: List[Float64], mut dy: List[Float64]) {rate}:
            for i in range(len(v)):
                dy[i] = rate

        _ = a.cash_karp(fixed, h)
        for i in range(len(y)):
            assert_equal(a.state()[i], rate * h)
            assert_equal(a.estimate()[i], Float64(0))
    var initial = List[Float64](length=19, fill=1)
    var b = ExplicitStepper[8](0, initial)

    def resize(t: Float64, v: List[Float64], mut dy: List[Float64]):
        growth(t, v, dy)
        if t > 0:
            dy.clear()

    with assert_raises(error=StepError.invalid_derivative(2)):
        _ = b.cash_karp(resize, 0.25)
    _ = b.modified_midpoint(growth, 0.25, 8)
    for x in b.state():
        assert_true(abs(x - exp(Float64(0.25))) < 1e-4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
