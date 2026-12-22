"""Scheduling certificates and exhaustive planning models."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan
from datastructures import (
    WeightedJob,
    JobSchedule,
    PlanningError,
    weighted_schedule,
)


def _optimal(jobs: ImmSpan[WeightedJob, _]) -> Int:
    var best = 0
    for mask in range(1 << len(jobs)):
        var reward = 0
        var valid = True
        for i in range(len(jobs)):
            if (mask >> i) & 1:
                reward += jobs[i].reward
                for j in range(i):
                    if (
                        (mask >> j) & 1
                        and jobs[i].finish > jobs[j].start
                        and jobs[j].finish > jobs[i].start
                    ):
                        valid = False
        if valid:
            best = max(best, reward)
    return best


def _check_jobs(
    jobs: ImmSpan[WeightedJob, _], plan: JobSchedule, expected: Int
) raises:
    var seen = List[Bool](length=len(jobs), fill=False)
    var end = Int.min
    var total = 0
    for index in plan.jobs:
        assert_true(0 <= index and index < len(jobs))
        assert_true(not seen[index])
        seen[index] = True
        assert_true(jobs[index].start >= end)
        end = jobs[index].finish
        total += jobs[index].reward
    assert_equal(total, plan.reward)
    assert_equal(total, expected)


def test_weighted_subsets() raises:
    var state = UInt64(20261222)
    for n in range(12):
        for _ in range(64):
            var jobs = List[WeightedJob]()
            for _ in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var start = Int(state >> 61) - 4
                var duration = Int((state >> 40) & 3)
                jobs.append(
                    WeightedJob(start, start + duration, Int(state & 15) - 4)
                )
            var copy = jobs.copy()
            _check_jobs(jobs, weighted_schedule(jobs), _optimal(copy))
            for i in range(n):
                assert_equal(jobs[i].start, copy[i].start)
                assert_equal(jobs[i].finish, copy[i].finish)
                assert_equal(jobs[i].reward, copy[i].reward)


def test_weighted_touching_and_empty() raises:
    var jobs: List[WeightedJob] = [
        WeightedJob(2, 2, 2),
        WeightedJob(2, 5, 4),
        WeightedJob(-1, 2, 5),
        WeightedJob(2, 2, 1),
        WeightedJob(0, 5, 11),
        WeightedJob(2, 5, 4),
    ]
    var plan = weighted_schedule(jobs)
    _check_jobs(jobs, plan, 12)
    var expected: List[Int] = [2, 0, 3, 1]
    assert_equal(plan.jobs, expected)
    jobs.clear()
    assert_equal(plan.jobs, expected)
    jobs.append(WeightedJob(Int.min, Int.max, Int.min))
    jobs.append(WeightedJob(0, 0, 0))
    assert_equal(len(weighted_schedule(jobs).jobs), 0)
    jobs.append(WeightedJob(Int.min, 0, Int.max))
    _check_jobs(jobs, weighted_schedule(jobs), Int.max)
    jobs.append(WeightedJob(0, 0, 1))
    with assert_raises(error=PlanningError.cost_overflow()):
        _ = weighted_schedule(jobs)
    jobs.append(WeightedJob(1, 0, 7))
    with assert_raises(error=PlanningError.invalid_interval(4)):
        _ = weighted_schedule(jobs)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
