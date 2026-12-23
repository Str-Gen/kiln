"""Scheduling and costed plans with original coordinates. See docs/planning.md."""

from std.collections import ImmSpan
from std.sys import size_of
from std.collections.binary_heap import BinaryHeap
from .bounds import _bound_index


union PlanningError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid planning input or an unrepresentable optimum."""

    case invalid_interval(Int)
    case cost_overflow()
    case negative_dimension(Int)
    case incompatible_chain(Int)
    case table_too_large()
    case invalid_grid()


@fieldwise_init
struct WeightedJob(ImplicitlyCopyable):
    """A signed reward for a job with start <= finish. Instants are allowed."""

    var start: Int
    var finish: Int
    var reward: Int


@fieldwise_init
struct JobSchedule(Copyable, Movable):
    """Owned original job indices in execution order and their total reward.

    Copying takes linear time and space in selected jobs. Moving is constant.
    """

    var reward: Int
    var jobs: List[Int]


def _job_order(jobs: ImmSpan[WeightedJob, _]) raises PlanningError -> List[Int]:
    var order = List[Int](capacity=len(jobs))
    for i in range(len(jobs)):
        if jobs[i].start > jobs[i].finish:
            raise PlanningError.invalid_interval(i)
        order.append(i)

    def before(x: Int, y: Int) {jobs} -> Bool:
        if jobs[x].finish != jobs[y].finish:
            return jobs[x].finish < jobs[y].finish
        return jobs[x].start < jobs[y].start

    sort[stable=True](order, before)
    return order^


def _job_prefix(
    jobs: ImmSpan[WeightedJob, _], order: ImmSpan[Int, _], i: Int
) -> Int:
    return _bound_index(
        order[:i],
        jobs[order[i]].start,
        lambda idx, t {jobs}: jobs[idx].finish <= t,
    )


def weighted_schedule(
    jobs: ImmSpan[WeightedJob, _]
) raises PlanningError -> JobSchedule:
    """Maximize reward with each selected finish <= the next selected start.

    Require start <= finish, checked in original order. Instant jobs may
    chain at either endpoint, never inside another selected job. Allow
    an empty solution of reward zero. Process by (finish,start,index),
    preferring to skip the current job on ties. Reject an optimum above
    Int.max. O(1+n log(n+1)) worst-case time and O(n) scratch and output.
    No input mutation or escaping references. Failure publishes no plan.
    """
    var order = _job_order(jobs)
    var best = List[Int](capacity=len(jobs))
    var link = List[Int](capacity=len(jobs))
    var total = 0
    for i in range(len(order)):
        var p = _job_prefix(jobs, order, i)
        var base = best[p - 1] if p else 0
        var gain = jobs[order[i]].reward
        if gain > Int.max - base:
            raise PlanningError.cost_overflow()
        var take = base + gain
        link.append(p if take > total else -1)
        total = max(total, take)
        best.append(total)
    var selected = List[Int]()
    var count = len(jobs)
    while count:
        count -= 1
        if link[count] >= 0:
            selected.append(order[count])
            count = link[count]
    selected.reverse()
    return JobSchedule(total, selected^)


@fieldwise_init
struct Booking(ImplicitlyCopyable):
    """One half-open occupancy [start,finish). Empty uses no room."""

    var start: Int
    var finish: Int


@fieldwise_init
struct RoomPlan(Copyable, Movable):
    """Minimum room count and one owned room number per original booking.

    Numbers are zero-based, with -1 for no occupancy. Copying needs O(n)
    time and space. Moves take O(1).
    """

    var count: Int
    var rooms: List[Int]


@fieldwise_init
struct _Release(Comparable, ImplicitlyCopyable):
    var finish: Int
    var room: Int

    # BinaryHeap is a max-heap. Reverse lexicographic priority without
    # negating the finish, which may be at an integer extreme.
    def __lt__(self, other: Self) -> Bool:
        if self.finish != other.finish:
            return self.finish > other.finish
        return self.room > other.room

    def __eq__(self, other: Self) -> Bool:
        return self.finish == other.finish and self.room == other.room


def assign_rooms(items: ImmSpan[Booking, _]) raises PlanningError -> RoomPlan:
    """Assign a minimum number of rooms to half-open intervals.

    Check start <= finish in input order. Empty bookings get -1 and an
    empty input needs zero rooms. Process simultaneous starts by input
    position and reuse the earliest release, breaking ties by room number.
    No mutation, partial result on failure or retained borrows. O(1+n
    log(n+1)) worst-case time with O(n) scratch and output.
    """
    var order = List[Int]()
    for i in range(len(items)):
        if items[i].finish < items[i].start:
            raise PlanningError.invalid_interval(i)
        if items[i].finish > items[i].start:
            order.append(i)
    sort[stable=True](
        order, lambda x, y {items}: items[x].start < items[y].start
    )
    var heap = BinaryHeap[_Release]()
    var rooms = List[Int](length=len(items), fill=-1)
    for i in order:
        var room = len(heap)
        if len(heap) and heap.peek().finish <= items[i].start:
            room = heap.pop().room
        heap.push(_Release(items[i].finish, room))
        rooms[i] = room
    return RoomPlan(len(heap), rooms^)


@fieldwise_init
struct MatrixShape(ImplicitlyCopyable):
    """Numbers of rows and columns. Zero is a valid dimension."""

    var rows: Int
    var cols: Int


@fieldwise_init
struct ChainProduct(ImplicitlyCopyable):
    """Multiply adjacent partial products [first,split) and [split,stop)."""

    var first: Int
    var split: Int
    var stop: Int


@fieldwise_init
struct MatrixChainPlan(Copyable, Movable):
    """Minimum scalar multiplication count and owned postorder products.

    Original matrix numbers are zero-based. Copying is linear in products.
    Moving takes O(1).
    """

    var cost: Int
    var products: List[ChainProduct]


def _chain_cost(left: Int, right: Int, a: Int, b: Int, c: Int) -> Int:
    # Negative is an unreachable cost. No overflowing intermediate is formed.
    if left < 0 or right < 0 or left > Int.max - right:
        return -1
    var base = left + right
    if not a or not b or not c:
        return base
    if a > (Int.max - base) // b // c:
        return -1
    return base + a * b * c


def matrix_chain(
    shapes: ImmSpan[MatrixShape, _]
) raises PlanningError -> MatrixChainPlan:
    """Choose a parenthesization for conventional dense matrix products.

    Check nonnegative dimensions and compatibility in original order.
    Empty and single chains use zero operations. Choose the first split
    of minimum cost for each range. Reject an unrepresentable table size
    or optimum. No multiplication of data, input mutation, partial result
    on failure or retained reference. O(1+n³) time, O(n²) scratch and
    O(n) output.
    """
    var n = len(shapes)
    for i in range(n):
        if shapes[i].rows < 0 or shapes[i].cols < 0:
            raise PlanningError.negative_dimension(i)
        if i and shapes[i - 1].cols != shapes[i].rows:
            raise PlanningError.incompatible_chain(i)
    if n < 2:
        return MatrixChainPlan(0, List[ChainProduct]())
    if n > Int.max // size_of[Int]() // n:
        raise PlanningError.table_too_large()
    var best = List[Int](length=n * n, fill=-1)
    var cut = List[Int](length=n * n, fill=0)
    for i in range(n):
        best[i * n + i] = 0
    for length in range(2, n + 1):
        for i in range(n - length + 1):
            var j = i + length - 1
            var at = i * n + j
            for k in range(i + 1, j + 1):
                var cost = _chain_cost(
                    best[i * n + k - 1],
                    best[k * n + j],
                    shapes[i].rows,
                    shapes[k].rows,
                    shapes[j].cols,
                )
                if cost >= 0 and (best[at] < 0 or cost < best[at]):
                    best[at] = cost
                    cut[at] = k
    if best[n - 1] < 0:
        raise PlanningError.cost_overflow()
    # Reverse root-right-left order to execute children before each parent.
    var stack = List[Tuple[Int, Int]]()
    var products = List[ChainProduct](capacity=n - 1)
    stack.append((0, n))
    while len(stack):
        var (i, j) = stack.pop()
        var k = cut[i * n + j - 1]
        products.append(ChainProduct(i, k, j))
        if k - i > 1:
            stack.append((i, k))
        if j - k > 1:
            stack.append((k, j))
    products.reverse()
    return MatrixChainPlan(best[n - 1], products^)


@fieldwise_init
struct GridPath(Copyable, Movable):
    """Minimum signed cost and owned row-major cell indices from start to end.

    Copying takes linear time and space in path length. Moves are constant.
    """

    var cost: Int
    var cells: List[Int]


comptime _GridCost = SIMD[DType.int128, 1]


def minimum_grid_path(
    costs: ImmSpan[Int, _], blocked: ImmSpan[Bool, _], rows: Int, cols: Int
) raises PlanningError -> Optional[GridPath]:
    """Go right or down between opposite corners, paying for both endpoints.

    Require nonnegative dimensions and exactly rows*cols entries in
    each row-major input. Blocked cells cannot be visited. Prefer an
    arrival from above on ties. Return None for either empty axis or
    no route. Reject an optimum outside Int. No mutation, partial
    result or escaping borrow. O(1+rows*cols) time and scratch, and
    O(rows+cols) output for a successful path.
    """
    if rows < 0 or cols < 0 or (rows and cols > Int.max // rows):
        raise PlanningError.invalid_grid()
    if rows * cols != len(costs) or len(blocked) != len(costs):
        raise PlanningError.invalid_grid()
    if not len(costs) or blocked[0] or blocked[len(costs) - 1]:
        return None
    # Zero means unreachable. One and two mean up and left. Three
    # marks the origin. A reachable path visits at most Int.max cells.
    var parent = List[UInt8](length=len(costs), fill=0)
    var best = List[_GridCost](length=cols, fill=0)
    parent[0] = 3
    best[0] = _GridCost(costs[0])
    for i in range(1, len(costs)):
        if blocked[i]:
            continue
        var col = i % cols
        var above = i >= cols and parent[i - cols] != 0
        var left = col > 0 and parent[i - 1] != 0
        if above and (not left or best[col] <= best[col - 1]):
            parent[i] = 1
            best[col] += _GridCost(costs[i])
        elif left:
            parent[i] = 2
            best[col] = best[col - 1] + _GridCost(costs[i])
    var idx = len(costs) - 1
    if not parent[idx]:
        return None
    var total = best[cols - 1]
    if total < _GridCost(Int.min) or total > _GridCost(Int.max):
        raise PlanningError.cost_overflow()
    var cells = List[Int](capacity=rows - 1 + cols)
    while idx:
        cells.append(idx)
        idx -= cols if parent[idx] == 1 else 1
    cells.append(0)
    cells.reverse()
    return Optional[GridPath](GridPath(Int(total), cells^))
