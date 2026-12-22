"""Scheduling certificates and exhaustive planning models."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan
from datastructures import (
    Booking,
    RoomPlan,
    assign_rooms,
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


def _peak(items: ImmSpan[Booking, _]) -> Int:
    var arrivals = List[Int]()
    var departures = List[Int]()
    for item in items:
        if item.start < item.finish:
            arrivals.append(item.start)
            departures.append(item.finish)
    sort(arrivals)
    sort(departures)
    var left = 0
    var best = 0
    for i in range(len(arrivals)):
        while departures[left] <= arrivals[i]:
            left += 1
        best = max(best, i + 1 - left)
    return best


def _occupancy(items: ImmSpan[Booking, _], plan: RoomPlan) raises:
    assert_equal(plan.count, _peak(items))
    assert_equal(len(plan.rooms), len(items))
    var used = List[Bool](length=plan.count, fill=False)
    for i in range(len(items)):
        var room = plan.rooms[i]
        if items[i].start == items[i].finish:
            assert_equal(room, -1)
            continue
        assert_true(0 <= room and room < plan.count)
        used[room] = True
        for j in range(i):
            if plan.rooms[j] == room:
                assert_true(
                    items[i].start >= items[j].finish
                    or items[j].start >= items[i].finish
                )
    for occupied in used:
        assert_true(occupied)


def test_rooms_peak_and_conflicts() raises:
    var state = UInt64(20261222)
    for n in range(65):
        for _ in range(16):
            var data = List[Booking]()
            for _ in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var start = Int(state >> 59) - 16
                data.append(Booking(start, start + Int((state >> 40) & 7)))
            _occupancy(data, assign_rooms(data))


def test_rooms_half_open_ties() raises:
    var data: List[Booking] = [
        Booking(3, 5),
        Booking(1, 3),
        Booking(1, 3),
        Booking(3, 4),
        Booking(2, 2),
        Booking(3, 3),
    ]
    var plan = assign_rooms(data)
    _occupancy(data, plan)
    var expected: List[Int] = [0, 0, 1, 1, -1, -1]
    assert_equal(plan.rooms, expected)
    data.clear()
    assert_equal(plan.rooms, expected)
    data.append(Booking(Int.min, Int.min))
    data.append(Booking(Int.max, Int.max))
    _occupancy(data, assign_rooms(data))
    data.append(Booking(Int.min, 0))
    data.append(Booking(0, Int.max))
    data.append(Booking(Int.min, Int.max))
    _occupancy(data, assign_rooms(data))
    data.append(Booking(Int.max, Int.min))
    with assert_raises(error=PlanningError.invalid_interval(5)):
        _ = assign_rooms(data)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
