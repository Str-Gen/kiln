"""Scheduling costs and the separate expense of checking witnesses."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
    minimum_grid_path,
    GridPath,
    MatrixShape,
    MatrixChainPlan,
    matrix_chain,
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


def _chain_data(n: Int, mode: Int, v: Int) -> List[MatrixShape]:
    var shapes = List[MatrixShape]()
    var state = UInt64(20261222 + 17 * v)
    var d = 0
    for i in range(n + 1):
        state = state * 6364136223846793005 + 1442695040888963407
        var next = 1 + Int(state >> 58)
        if mode == 1:
            next = 16 + v
        elif mode == 2:
            next = 1 if i % 2 else 64 + v
        if i:
            shapes.append(MatrixShape(d, next))
        d = next
    return shapes^


def _top_down(
    data: List[MatrixShape], i: Int, j: Int, mut memo: List[Int]
) -> Int:
    if j - i == 1:
        return 0
    var index = i * len(data) + j - 1
    if memo[index] < 0:
        var best = Int.max
        for k in range(i + 1, j):
            var left = _top_down(data, i, k, memo)
            var right = _top_down(data, k, j, memo)
            best = min(
                best,
                left + right + data[i].rows * data[k].rows * data[j - 1].cols,
            )
        memo[index] = best
    return memo[index]


def _chain_check(data: List[MatrixShape], plan: MatrixChainPlan) raises -> Int:
    var live = List[Int]()
    for i in range(len(data)):
        live.append(i + 1)
    var total = 0
    for p in plan.products:
        assert_true(
            0 <= p.first
            and p.first < p.split
            and p.split < p.stop
            and p.stop <= len(data)
        )
        assert_equal(live[p.first], p.split)
        assert_equal(live[p.split], p.stop)
        live[p.first] = p.stop
        live[p.split] = -1
        total += data[p.first].rows * data[p.split].rows * data[p.stop - 1].cols
    assert_equal(live[0], len(data))
    assert_equal(total, plan.cost)
    return total


def _chains(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[MatrixShape]]()
    var plans = List[MatrixChainPlan]()
    for v in range(2):
        var data = _chain_data(n, mode, v)
        var plan = matrix_chain(data)
        var memo = List[Int](length=n * n, fill=-1)
        assert_equal(_chain_check(data, plan), _top_down(data, 0, n, memo))
        plans.append(plan^)
        inputs.append(data^)
    var turns = max(2, min(4096, 1048576 // n // n // n))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    check += _chain_check(data, plans[i % 2])
                else:
                    var plan = matrix_chain(black_box(data[:]))
                    keep(plan)
                    check += plan.cost
            report(
                label,
                n,
                "check" if validate else "plan",
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _terrain(n: Int, mode: Int, v: Int) -> Tuple[List[Int], List[Bool]]:
    var costs = List[Int]()
    var blocked = List[Bool]()
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        for j in range(n + 3):
            state = state * 6364136223846793005 + 1442695040888963407
            costs.append(Int(state >> 58) - 32 if mode != 3 else v)
            var wall = mode == 1 and i > 0 and j < n + 2 and (state & 7) == 0
            if mode == 2 and i == n // 2:
                wall = True
            blocked.append(wall)
    return (costs^, blocked^)


def _forward(costs: List[Int], blocked: List[Bool], cols: Int) -> Int:
    var d = List[Int](length=len(costs), fill=Int.max)
    if not blocked[0]:
        d[0] = costs[0]
    for i in range(len(costs)):
        if d[i] != Int.max:
            if i % cols + 1 < cols and not blocked[i + 1]:
                d[i + 1] = min(d[i + 1], d[i] + costs[i + 1])
            if i + cols < len(costs) and not blocked[i + cols]:
                d[i + cols] = min(d[i + cols], d[i] + costs[i + cols])
    return d[len(costs) - 1]


def _path_certificate(
    costs: List[Int], blocked: List[Bool], rows: Int, cols: Int, path: GridPath
) raises:
    assert_equal(len(path.cells), rows + cols - 1)
    var prev = 0
    var total = 0
    for k in range(len(path.cells)):
        var i = path.cells[k]
        assert_true(0 <= i and i < len(costs) and not blocked[i])
        if k:
            assert_true(i == prev + cols or (i == prev + 1 and i % cols != 0))
        else:
            assert_equal(i, 0)
        total += costs[i]
        prev = i
    assert_equal(prev, len(costs) - 1)
    assert_equal(total, path.cost)


def _grids(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[Tuple[List[Int], List[Bool]]]()
    var paths = List[Optional[GridPath]]()
    for v in range(2):
        var pair = _terrain(n, mode, v)
        var path = minimum_grid_path(pair[0], pair[1], n, n + 3)
        var expected = _forward(pair[0], pair[1], n + 3)
        assert_equal(Bool(path), expected != Int.max)
        if path:
            assert_equal(path.value().cost, expected)
            _path_certificate(pair[0], pair[1], n, n + 3, path.value())
        paths.append(path^)
        inputs.append(pair^)
    var turns = max(2, min(4096, 131072 // n // (n + 3)))
    comptime for validate in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                keep(data)
                comptime if validate:
                    ref saved = paths[i % 2]
                    if saved:
                        _path_certificate(
                            data[0], data[1], n, n + 3, saved.value()
                        )
                    check += saved.value().cost if saved else 99887766
                else:
                    var answer = minimum_grid_path(
                        black_box(data[0][:]), black_box(data[1][:]), n, n + 3
                    )
                    keep(answer)
                    check += answer.value().cost if answer else 99887766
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
    for n in [2, 7, 32, 129]:
        _chains(n, 0, "chain-random")
        _chains(n, 1, "chain-square")
        _chains(n, 2, "chain-skew")
    for n in [3, 16, 65, 257]:
        _grids(n, 0, "grid-open")
        _grids(n, 1, "grid-mixed")
        _grids(n, 2, "grid-wall")
        _grids(n, 3, "grid-ties")
