from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from std.math import nextafter
from datastructures import (
    StepBudget,
    StepError,
    Dopri5,
    IntegrationStatus,
    integrate_times,
    integrate_adaptive,
)


def ignore(t: Float64, y: List[Float64]) raises:
    pass


def growth(t: Float64, y: List[Float64], mut dy: List[Float64]):
    dy[0] = y[0]


def test_counts_and_reset() raises:
    for total in range(11):
        for gap in range(7):
            var b = StepBudget(total, gap)
            var used = 0
            var between = 0
            for i in range(70):
                if i % 5 == 1:
                    b.observed()
                    between = 0
                var ok = used < total and between < gap
                assert_equal(b.consume(), ok)
                if ok:
                    used += 1
                    between += 1
                assert_equal(b.used(), used)
                assert_equal(b.since_observation(), between)
    with assert_raises(error=StepError.invalid_budget()):
        _ = StepBudget(-1, 5)
    with assert_raises(error=StepError.invalid_budget()):
        _ = StepBudget(1, -1)
    with assert_raises(error=StepError.invalid_budget()):
        _ = StepBudget(Int.max, 1)


def test_one_trial_and_retry_proposal() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(0, y)
    var zero = integrate_adaptive(a, growth, ignore, 2, 2, max_attempts=0)
    assert_equal(zero.status, IntegrationStatus.attempt_limit)
    assert_equal(zero.observations, 1)
    assert_equal(zero.evaluations, 0)
    var r = integrate_adaptive(a, growth, ignore, 2, 2, max_attempts=1)
    assert_equal(r.status, IntegrationStatus.attempt_limit)
    assert_equal(r.accepted, 0)
    assert_equal(r.rejected, 1)
    assert_equal(r.evaluations, 7)
    assert_true(r.next_step > 0 and r.next_step < 2)
    assert_equal(a.time(), Float64(0))
    var retry = integrate_adaptive(a, growth, ignore, 2, r.next_step)
    assert_equal(retry.status, IntegrationStatus.completed)
    assert_equal(a.time(), Float64(2))


def test_unobserved_accepted_steps_count() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(0, y)
    var times: List[Float64] = [0, 2]
    var r = integrate_times(a, growth, ignore, times, 0.01, max_between=2)
    assert_equal(r.status, IntegrationStatus.interval_limit)
    assert_equal(r.accepted, 2)
    assert_equal(r.observations, 1)
    assert_true(a.time() > 0 and a.time() < 2)
    var b = Dopri5(0, y)
    var other = integrate_adaptive(b, growth, ignore, 2, 0.01, max_between=2)
    assert_equal(other.status, IntegrationStatus.completed)
    assert_true(other.accepted > 2)


def test_rejection_at_resolution_limit() raises:
    var y: List[Float64] = [1]
    var a = Dopri5(1, y)
    var end = nextafter(Float64(1), Float64(2))

    def stiff(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = v[0] * 1e16

    var r = integrate_adaptive(a, stiff, ignore, end, 1)
    assert_equal(r.status, IntegrationStatus.resolution_limit)
    assert_equal(r.rejected, 1)
    assert_equal(r.accepted, 0)
    assert_equal(r.next_step, Float64(0))
    assert_equal(a.time(), Float64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
