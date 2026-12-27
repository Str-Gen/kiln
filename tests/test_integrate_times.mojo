from std.math import exp, nan, sin, cos
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import Dopri5, integrate_times, IntegrationStatus, DenseStep


def ramp(t: Float64, v: List[Float64], mut dy: List[Float64]):
    dy[0] = t


def test_one_step_many_times_and_duplicates() raises:
    var y: List[Float64] = [1]
    for sign in [-1, 1]:
        var a = Dopri5(0, y)
        var grid = List[Float64]()
        for i in range(65):
            grid.append(Float64(sign * i) / 64)
            if i % 7 == 0:
                grid.append(grid[len(grid) - 1])
        var times = List[Float64]()
        var values = List[Float64]()

        def obs(t: Float64, v: List[Float64]) raises {mut values, mut times}:
            times.append(t)
            values.append(v[0])

        var r = integrate_times(a, ramp, obs, grid, Float64(sign))
        assert_equal(r.status, IntegrationStatus.completed)
        assert_equal(r.accepted, 1)
        assert_equal(r.observations, len(grid))
        assert_equal(r.evaluations, 7)
        assert_equal(times, grid)
        var interval = DenseStep(a)
        for i in range(len(grid)):
            var t = times[i]
            assert_true(abs(values[i] - (1 + t * t * 0.5)) < 1e-14)
            assert_equal(values[i], interval.component(t, 0))


def test_grid_validation_precedes_calls() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(0, y)
    var seen = 0

    def obs(t: Float64, v: List[Float64]) raises {mut seen}:
        seen += 1

    var g: List[Float64] = [0, 0.5, 1, 0.9]
    with assert_raises(contains="invalid_step"):
        _ = integrate_times(a, ramp, obs, g, 0.1)
    g[3] = nan[.float64]()
    with assert_raises(contains="nonfinite_input"):
        _ = integrate_times(a, ramp, obs, g, 0.1)
    var empty = integrate_times(a, ramp, obs, g[:0], 0.1)
    assert_equal(empty.observations, 0)
    assert_equal(seen, 0)
    assert_equal(a.time(), Float64(0))
    var same: List[Float64] = [0, 0, 0]
    var r = integrate_times(a, ramp, obs, same, 0.1)
    assert_equal(seen, 3)
    assert_equal(r.evaluations, 0)


def test_oscillator_irregular_times() raises:
    var y: List[Float64] = [1, 0]
    var a = Dopri5(0, y)
    var times: List[Float64] = [
        0.01,
        0.025,
        0.4,
        1,
        1,
        1.05,
        3,
        3.141,
        4.2,
        5,
        7.99,
        8,
    ]

    def f(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = v[1]
        dy[1] = -v[0]

    def obs(t: Float64, v: List[Float64]) raises:
        assert_true(abs(v[0] - cos(t)) < 3e-9)
        assert_true(abs(v[1] + sin(t)) < 3e-9)

    var r = integrate_times(
        a, f, obs, times, 1, absolute_tolerance=1e-11, relative_tolerance=1e-11
    )
    assert_equal(r.observations, len(times))
    assert_equal(a.time(), Float64(8))


def test_error_on_interior_sample() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(0, y)
    var times: List[Float64] = [0.2, 0.3, 1]

    def obs(t: Float64, v: List[Float64]) raises:
        if t == 0.3:
            raise Error("failed between endpoints")

    with assert_raises(contains="failed between endpoints"):
        _ = integrate_times(a, ramp, obs, times, 1)
    assert_equal(a.time(), Float64(1))


def test_dense_groups_match_component_on_odd_slices() raises:
    for sign in [-1, 1]:
        var y = List[Float64](capacity=35)
        for i in range(35):
            y.append(Float64(i - 13) / 8)
        var grid = List[Float64]()
        for j in range(18):
            grid.append(Float64(j * sign) / 272)

        def f(t: Float64, x: List[Float64], mut dy: List[Float64]):
            for i in range(len(x)):
                dy[i] = x[i] * 0.1 if i % 2 else 1

        var h = Float64(sign) / 16
        var ref_step = Dopri5(0, y)
        _ = ref_step.trial(f, h)
        ref_step.accept()
        var dense = DenseStep(ref_step)

        def obs(t: Float64, v: List[Float64]) raises {dense}:
            for i in range(len(v)):
                assert_equal(v[i], dense.component(t, i))

        comptime for j in range(5):
            var a = Dopri5(0, y)
            var r = integrate_times[1 << j](a, f, obs, grid, h)
            assert_equal(r.observations, len(grid))
            assert_equal(r.accepted, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
