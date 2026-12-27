"""Time adaptive endpoints, dense grids, bounded claims and observer lists."""
from std.benchmark import keep
from datastructures import (
    Dopri5,
    integrate_times,
    integrate_adaptive,
    IntegrationStatus,
    ObserverList,
    ODEObserver,
    StepBudget,
)
from timing import header, measure


def _rhs(t: Float64, y: List[Float64], mut dy: List[Float64]):
    for i in range(len(y)):
        dy[i] = -0.25 * y[i]


@fieldwise_init
struct _Entry(ODEObserver):
    var i: Int
    var total: Float64

    def observe(mut self, time: Float64, state: List[Float64]) raises:
        self.total += state[self.i] + time


def _grid[
    w: Int
](n: Int, label: StringSpan, y: List[Float64], times: List[Float64]):
    def grid(i: Int) {y, times, n} -> Int:
        try:
            var a = Dopri5(0, y)
            var total = Float64(0)

            def collect(t: Float64, v: List[Float64]) raises {n, mut total}:
                keep(v)
                total += v[n - 1]

            var report = integrate_times[w](
                a,
                _rhs,
                collect,
                times,
                0.5,
                absolute_tolerance=1e-10,
                relative_tolerance=1e-10,
            )
            keep(report)
            if report.status != IntegrationStatus.completed:
                return -999999999
            return Int(total * 1e5)
        except:
            return -999999999

    measure("grid", n, label, max(2, 256 // n), grid)


def _run(n: Int):
    var y = List[Float64](capacity=n)
    for i in range(n):
        y.append(Float64((i * 37 + 9) % 113 - 52) / 8)
    var times = List[Float64](capacity=257)
    for i in range(257):
        times.append(Float64(i) / 256)

    def advance(i: Int) {y, n} -> Int:
        try:
            var a = Dopri5(0, y)

            def watch(t: Float64, v: List[Float64]) raises:
                keep(v)

            var report = integrate_adaptive(
                a,
                _rhs,
                watch,
                1,
                0.5,
                absolute_tolerance=1e-10,
                relative_tolerance=1e-10,
            )
            keep(report)
            if report.status != IntegrationStatus.completed:
                return -999999999
            return Int(a.state()[n - 1] * 1e5)
        except:
            return -999999999

    def fan(i: Int) {y, times, n} -> Int:
        try:
            var group = ObserverList[_Entry]()
            for j in range(n):
                group.append(_Entry(j, 0))
            for t in times:
                group.observe(t, y)
            keep(group)
            var total = Float64(0)
            for k in range(n):
                total += group[k].total
            return Int(total * 256)
        except:
            return -999999999

    def limit(i: Int) {n} -> Int:
        try:
            var b = StepBudget(1024, n)
            for j in range(1024):
                if j % n == 0:
                    b.observed()
                if not b.consume():
                    return -999999999
            keep(b)
            return b.used() + b.since_observation()
        except:
            return -999999999

    measure("adaptive", n, "checked", max(2, 512 // n), advance)
    _grid[1](n, "1", y, times)
    _grid[2](n, "2", y, times)
    _grid[4](n, "4", y, times)
    _grid[8](n, "8", y, times)
    _grid[16](n, "16", y, times)
    measure("list", n, "checked", max(2, 1024 // n), fan)
    measure("limit", n, "checked", 64, limit)


def main():
    header()
    for n in [1, 3, 17, 65, 257]:
        _run(n)
