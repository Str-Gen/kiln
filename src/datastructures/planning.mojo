"""Scheduling and costed plans with original coordinates. See docs/planning.md."""

from std.collections import ImmSpan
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
