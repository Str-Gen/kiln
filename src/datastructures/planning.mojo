"""Scheduling and costed plans with original coordinates. See docs/planning.md."""

from std.collections import ImmSpan
from std.collections.binary_heap import BinaryHeap
from .bounds import _bound_index


union PlanningError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid planning input or an unrepresentable optimum."""

    case invalid_interval(Int)
    case cost_overflow()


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
