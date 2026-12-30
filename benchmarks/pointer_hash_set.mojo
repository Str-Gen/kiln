"""Time projected owner lookup and reversible transfers."""

from std.benchmark import keep
from std.memory import OwnedPointer
from datastructures import PointerKey, PointerHashSet
from value_timing import header, measure


@fieldwise_init
struct _Job(Movable):
    var id: Int
    var team: Int


struct _ById(PointerKey):
    comptime Element = _Job
    comptime Key = Int

    @staticmethod
    def key(job: _Job) -> Int:
        return job.id


struct _ByTeam(PointerKey):
    comptime Element = _Job
    comptime Key = Int

    @staticmethod
    def key(job: _Job) -> Int:
        return job.team


def _spread(k: Int) -> UInt64:
    return UInt64(k) * 11400714819323198485


def _case[w: Int](n: Int) raises:
    comptime Index = PointerHashSet[_ById, _spread, w]
    var reps = max(1, 4096 // n)

    def build() raises {n} -> UInt64:
        var items = Index()
        for i in range(n):
            _ = items.add(OwnedPointer(_Job(i, i // 4)))
        keep(items)
        return UInt64(len(items) + items[n // 2].team)

    var jobs = Index()
    for i in range(n):
        _ = jobs.add(OwnedPointer(_Job(i, i // 4)))

    def find() raises {jobs, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            var k = 17 * i % n
            total = 257 * total + UInt64(jobs[k].team)
            total = 257 * total + UInt64(k + n in jobs)
        return total

    for sample in range(-2, 7):
        measure(0, n, w, sample, build, repetitions=reps)
        measure(1, n, w, sample, find, repetitions=reps)

    var ready = Index()
    ready.reserve(n)

    def exchange() raises {mut jobs, mut ready, n} -> UInt64:
        var moved = ready.merge(jobs)
        var middle = ready[n // 2].team
        return UInt64(257 * moved + middle + jobs.merge(ready))

    for sample in range(-2, 7):
        measure(2, n, w, sample, exchange, repetitions=reps)

    var teams = PointerHashSet[_ByTeam, _spread, w]()
    teams.reserve((n + 3) // 4)

    def assign() raises {mut jobs, mut teams, n} -> UInt64:
        var total = UInt64(0)
        for i in range(n):
            total = 257 * total + UInt64(teams.transfer(jobs, i))
        for t in range((n + 3) // 4):
            total = 257 * total + UInt64(teams[t].id)
            total = 257 * total + UInt64(jobs.transfer(teams, t))
        return total

    for sample in range(-2, 7):
        measure(3, n, w, sample, assign, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 4099, 65539]:
        comptime for w in [1, 8, 16, 32, 64]:
            _case[w](n)
