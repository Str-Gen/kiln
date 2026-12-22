"""Scheduling costs and the separate expense of checking witnesses."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
    Booking,
    RoomPlan,
    assign_rooms,
    WeightedJob,
    JobSchedule,
    weighted_schedule,
)
from timing import header, report


def _jobs(n: Int, mode: Int, v: Int) -> List[WeightedJob]:
    var out_data = List[WeightedJob](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var start = Int(state >> 56)
        var span = Int((state >> 40) & 7)
        if mode == 1:
            start = n - 1 - i
            span = 1
        elif mode == 2:
            start = 0
            span = 1
        elif mode == 3:
            span = 0
        out_data.append(
            WeightedJob(start, start + span, Int((state >> 32) & 63) - 16)
        )
    return out_data^


def _calendar(data: List[WeightedJob], mode: Int) -> Int:
    if mode != 0:
        var value = 0
        for item in data:
            if mode == 2:
                value = max(value, item.reward)
            else:
                value += max(0, item.reward)
        return value
    var best = List[Int](length=263, fill=0)
    for t in range(263):
        var reward = best[t - 1] if t else 0
        var bonus = 0
        for item in data:
            if item.finish == t:
                if item.start == t:
                    bonus += max(0, item.reward)
                else:
                    reward = max(reward, best[item.start] + item.reward)
        best[t] = reward + bonus
    return best[262]


def _job_score(data: List[WeightedJob], plan: JobSchedule) raises -> Int:
    var seen = List[Bool](length=len(data), fill=False)
    var end = Int.min
    var value = 0
    for i in plan.jobs:
        assert_true(0 <= i and i < len(data))
        assert_true(not seen[i] and end <= data[i].start)
        seen[i] = True
        end = data[i].finish
        value += data[i].reward
    assert_equal(plan.reward, value)
    return value


def _schedule(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[WeightedJob]]()
    var plans = List[JobSchedule]()
    for v in range(2):
        var data = _jobs(n, mode, v)
        var plan = weighted_schedule(data)
        assert_equal(_job_score(data, plan), _calendar(data, mode))
        plans.append(plan^)
        inputs.append(data^)
    var turns = max(2, min(4096, 32768 // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _job_score(data, plans[i % 2])
                else:
                    var plan = weighted_schedule(black_box(data[:]))
                    keep(plan)
                    check += plan.reward
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _room_count(items: List[Booking]) -> Int:
    var arrivals = List[Int]()
    var releases = List[Int]()
    for x in items:
        if x.start < x.finish:
            arrivals.append(x.start)
            releases.append(x.finish)
    sort(arrivals)
    sort(releases)
    var used = 0
    var best = 0
    for i in range(len(arrivals)):
        while releases[used] <= arrivals[i]:
            used += 1
        best = max(best, i + 1 - used)
    return best


def _room_check(
    items: List[Booking], order: List[Int], plan: RoomPlan
) raises -> Int:
    assert_equal(len(plan.rooms), len(items))
    var last = List[Int](length=plan.count, fill=Int.min)
    for i in order:
        var room = plan.rooms[i]
        if items[i].start == items[i].finish:
            assert_equal(room, -1)
        else:
            assert_true(0 <= room and room < plan.count)
            assert_true(last[room] <= items[i].start)
            last[room] = items[i].finish
    return plan.count


def _rooms(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[Booking]]()
    var orders = List[List[Int]]()
    var plans = List[RoomPlan]()
    for v in range(2):
        var source = _jobs(n, mode, v)
        var data = List[Booking]()
        var order = List[Int]()
        for i in range(n):
            data.append(Booking(source[i].start, source[i].finish))
            order.append(i)
        sort(order, lambda x, y {data}: data[x].start < data[y].start)
        var plan = assign_rooms(data)
        assert_equal(_room_check(data, order, plan), _room_count(data))
        plans.append(plan^)
        inputs.append(data^)
        orders.append(order^)
    var turns = max(2, min(4096, 32768 // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _room_check(data, orders[i % 2], plans[i % 2])
                else:
                    var plan = assign_rooms(black_box(data[:]))
                    keep(plan)
                    check += plan.count
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def main() raises:
    header()
    for n in [7, 64, 1025, 16385]:
        _schedule(n, 0, "jobs-random")
        _schedule(n, 1, "jobs-touch")
        _schedule(n, 2, "jobs-conflict")
        _schedule(n, 3, "jobs-instant")
    for n in [7, 64, 1025, 16385]:
        _rooms(n, 0, "rooms-random")
        _rooms(n, 1, "rooms-touch")
        _rooms(n, 2, "rooms-conflict")
        _rooms(n, 3, "rooms-empty")
