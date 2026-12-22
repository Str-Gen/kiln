"""Scheduling certificates and exhaustive planning models."""

from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan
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


def _all_costs(dims: ImmSpan[Int, _], a: Int, b: Int) -> List[Int]:
    var costs = List[Int]()
    if a + 1 == b:
        costs.append(0)
    for k in range(a + 1, b):
        var left = _all_costs(dims, a, k)
        var right = _all_costs(dims, k, b)
        for x in left:
            for y in right:
                costs.append(x + y + dims[a] * dims[k] * dims[b])
    return costs^


def _check_products(dims: ImmSpan[Int, _], plan: MatrixChainPlan) raises:
    var n = len(dims) - 1
    assert_equal(len(plan.products), n - 1)
    var live = List[Int]()
    for i in range(n):
        live.append(i + 1)
    var total = 0
    for p in plan.products:
        assert_true(
            0 <= p.first
            and p.first < p.split
            and p.split < p.stop
            and p.stop <= n
        )
        assert_equal(live[p.first], p.split)
        assert_equal(live[p.split], p.stop)
        live[p.first] = p.stop
        live[p.split] = -1
        total += dims[p.first] * dims[p.split] * dims[p.stop]
    assert_equal(live[0], n)
    assert_equal(total, plan.cost)


def test_matrix_chain_enumeration() raises:
    for n in range(1, 8):
        for mask in range(1 << (n + 1)):
            var dims = List[Int]()
            var matrices = List[MatrixShape]()
            for i in range(n + 1):
                dims.append(3 if (mask >> i) & 1 else 1)
                if i:
                    matrices.append(MatrixShape(dims[i - 1], dims[i]))
            var costs = _all_costs(dims, 0, n)
            sort(costs)
            var plan = matrix_chain(matrices)
            assert_equal(plan.cost, costs[0])
            _check_products(dims, plan)
    var example: List[MatrixShape] = [
        MatrixShape(30, 35),
        MatrixShape(35, 15),
        MatrixShape(15, 5),
        MatrixShape(5, 10),
        MatrixShape(10, 20),
        MatrixShape(20, 25),
    ]
    assert_equal(matrix_chain(example).cost, 15125)


def test_matrix_chain_cost_limits() raises:
    var data = List[MatrixShape]()
    assert_equal(matrix_chain(data).cost, 0)
    data.append(MatrixShape(Int.max, 1))
    data.append(MatrixShape(1, 1))
    assert_equal(matrix_chain(data).cost, Int.max)
    data.append(MatrixShape(1, 1))
    with assert_raises(error=PlanningError.cost_overflow()):
        _ = matrix_chain(data)
    data.append(MatrixShape(2, 1))
    with assert_raises(error=PlanningError.incompatible_chain(3)):
        _ = matrix_chain(data)
    data[3] = MatrixShape(1, -1)
    with assert_raises(error=PlanningError.negative_dimension(3)):
        _ = matrix_chain(data)
    var huge = Int.max // 3
    var shapes: List[MatrixShape] = [
        MatrixShape(huge, 1),
        MatrixShape(1, huge),
        MatrixShape(huge, 1),
    ]
    var plan = matrix_chain(shapes)
    assert_equal(plan.cost, huge * 2)
    assert_equal(plan.products[0].first, 1)
    var zero: List[MatrixShape] = [
        MatrixShape(Int.max, Int.max),
        MatrixShape(Int.max, 0),
    ]
    assert_equal(matrix_chain(zero).cost, 0)
    var equal = List[MatrixShape](length=65, fill=MatrixShape(2, 2))
    var tied = matrix_chain(equal)
    for i in range(64):
        assert_equal(tied.products[i].split, 64 - i)


def _walk(costs: List[Int], blocked: List[Bool], rows: Int, cols: Int) -> Int:
    var best = Int.max
    for moves in range(1 << (rows + cols - 2)):
        var i = 0
        var j = 0
        var total = costs[0]
        var valid = not blocked[0]
        for k in range(rows + cols - 2):
            if (moves >> k) & 1:
                i += 1
            else:
                j += 1
            if i >= rows or j >= cols or blocked[i * cols + j]:
                valid = False
                break
            total += costs[i * cols + j]
        if valid:
            best = min(best, total)
    return best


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


def test_grid_exhaustive() raises:
    var state = UInt64(20261222)
    for rows in range(1, 5):
        for cols in range(1, 5):
            if rows * cols > 12:
                continue
            for mask in range(1 << (rows * cols)):
                var costs = List[Int]()
                var blocked = List[Bool]()
                for i in range(rows * cols):
                    state = state * 6364136223846793005 + 1442695040888963407
                    costs.append(Int(state >> 60) - 8)
                    blocked.append(((mask >> i) & 1) != 0)
                var expected = _walk(costs, blocked, rows, cols)
                assert_equal(_forward(costs, blocked, cols), expected)
                var got = minimum_grid_path(costs, blocked, rows, cols)
                assert_equal(Bool(got), expected != Int.max)
                if got:
                    assert_equal(got.value().cost, expected)
                    _path_certificate(costs, blocked, rows, cols, got.value())


def test_grid_overflow_and_empty() raises:
    var costs: List[Int] = [Int.max, Int.max, Int.min]
    var blocked = List[Bool](length=3, fill=False)
    assert_equal(
        minimum_grid_path(costs, blocked, 1, 3).value().cost, Int.max - 1
    )
    with assert_raises(error=PlanningError.cost_overflow()):
        _ = minimum_grid_path(costs[:2], blocked[:2], 2, 1)
    costs[0] = Int.min
    costs[1] = -1
    with assert_raises(error=PlanningError.cost_overflow()):
        _ = minimum_grid_path(costs, blocked, 1, 3)
    blocked[2] = True
    assert_true(not minimum_grid_path(costs, blocked, 1, 3))
    assert_true(not minimum_grid_path(costs[:0], blocked[:0], 0, Int.max))
    with assert_raises(error=PlanningError.invalid_grid()):
        _ = minimum_grid_path(costs, blocked, 2, Int.max)
    with assert_raises(error=PlanningError.invalid_grid()):
        _ = minimum_grid_path(costs, blocked[:2], 1, 3)
    with assert_raises(error=PlanningError.invalid_grid()):
        _ = minimum_grid_path(costs, blocked, -1, -3)
    var ties = List[Int](length=9, fill=0)
    var clear = List[Bool](length=9, fill=False)
    var path = minimum_grid_path(ties, clear, 3, 3)
    var expected: List[Int] = [0, 1, 2, 5, 8]
    assert_equal(path.value().cells, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
