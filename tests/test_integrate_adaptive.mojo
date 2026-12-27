from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.math import exp, inf, nextafter
from datastructures import (
    Dopri5,
    integrate_adaptive,
    IntegrationStatus,
    StepError,
)


def zero(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = 0


def test_decay_counts_and_both_directions() raises:
    var y: List[Float64] = [1]
    for sign in [-1, 1]:
        var a = Dopri5(0, y)
        var calls = 0
        var times = List[Float64]()

        def rhs(
            t: Float64, v: List[Float64], mut dy: List[Float64]
        ) {mut calls}:
            calls += 1
            dy[0] = -v[0]

        def obs(t: Float64, v: List[Float64]) raises {mut times}:
            times.append(t)
            assert_true(abs(v[0] - exp(-t)) < 5e-10)

        var end = Float64(sign)
        var r = integrate_adaptive(
            a,
            rhs,
            obs,
            end,
            2 * end,
            absolute_tolerance=1e-11,
            relative_tolerance=1e-11,
        )
        assert_equal(r.status, IntegrationStatus.completed)
        assert_true(r.rejected > 0 and r.accepted > 1)
        assert_equal(len(times), r.accepted + 1)
        assert_equal(r.observations, len(times))
        assert_equal(r.attempts(), r.accepted + r.rejected)
        assert_equal(calls, 6 * r.attempts() + 1)
        assert_equal(r.evaluations, calls)
        assert_equal(r.time, end)
        assert_equal(a.time(), end)
        for i in range(1, len(times)):
            assert_true(Float64(sign) * (times[i] - times[i - 1]) > 0)


def test_clip_exact_mixed_scale_endpoint() raises:
    var y: List[Float64] = [1]
    for sign in [-1, 1]:
        var start = Float64(sign) * 1e30
        var end = Float64(-sign)
        var a = Dopri5(start, y)
        var seen = List[Float64]()

        def obs(t: Float64, v: List[Float64]) raises {mut seen}:
            seen.append(t)

        var r = integrate_adaptive(a, zero, obs, end, -2 * start)
        assert_equal(r.accepted, 1)
        assert_equal(a.time(), end)
        assert_equal(seen[1], end)
        assert_equal(len(seen), 2)
        var empty = integrate_adaptive(a, zero, obs, end, 1)
        assert_equal(empty.observations, 1)
        assert_equal(empty.evaluations, 0)


def test_invalid_arguments_and_resolution() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(1, y)
    var seen = 0

    def obs(t: Float64, v: List[Float64]) raises {mut seen}:
        seen += 1

    for bad in [Float64(0), Float64(-1), inf[.float64]()]:
        with assert_raises(contains="invalid_step"):
            _ = integrate_adaptive(a, zero, obs, 2, bad)
    with assert_raises(contains="nonfinite_input"):
        _ = integrate_adaptive(a, zero, obs, inf[.float64](), 1)
    with assert_raises(contains="invalid_tolerance"):
        _ = integrate_adaptive(
            a, zero, obs, 2, 1, absolute_tolerance=0, relative_tolerance=0
        )
    assert_equal(seen, 0)
    var r = integrate_adaptive(a, zero, obs, 2, 1e-30)
    assert_equal(r.status, IntegrationStatus.resolution_limit)
    assert_equal(r.attempts(), 0)
    assert_equal(r.next_step, Float64(0))
    assert_equal(seen, 1)
    var end = nextafter(Float64(1), Float64(2))
    var ok = integrate_adaptive(a, zero, obs, end, 1)
    assert_equal(ok.accepted, 1)
    assert_equal(a.time(), end)


def test_observer_failure_keeps_acceptance() raises:
    var y: List[Float64] = [4]
    var a = Dopri5(0, y)

    def obs(t: Float64, v: List[Float64]) raises:
        if t > 0:
            raise Error("stop here")

    with assert_raises(contains="stop here"):
        _ = integrate_adaptive(a, zero, obs, 4, 0.25)
    assert_equal(a.time(), Float64(0.25))
    assert_equal(a.state()[0], Float64(4))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
