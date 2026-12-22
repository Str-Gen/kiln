"""Replay draws against native reference constructions."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
    leave_one_out,
    OmissionEstimate,
    RunningStats,
    bootstrap_interval,
    AliasSampler,
    Reservoir,
)
from timing import header, report


def _draws(n: Int, k: Int, v: Int) -> List[Int]:
    var state = UInt64(20261222 + 17 * v)
    var draws = List[Int]()
    for bound in range(k + 1, n + 1):
        var bucket = 4294967296 // bound
        while True:
            state = state * 6364136223846793005 + 1442695040888963407
            var pick = Int(state >> 32) // bucket
            if pick < bound:
                draws.append(pick)
                break
    return draws^


def _sample[full: Bool](n: Int, k: Int, draws: List[Int]) raises -> List[Int]:
    comptime if full:
        var items = List[Int](capacity=n)
        for i in range(n):
            items.append(i)
            if i >= k:
                var j = draws[i - k]
                if i != j:
                    var v = items[j]
                    items[j] = items[i]
                    items[i] = v
        var result = List[Int](capacity=k)
        result.extend(items[:k])
        return result^
    else:
        var r = Reservoir[Int](k)

        def draw(bound: Int) {draws, k} -> Int:
            return draws[bound - k - 1]

        for i in range(n):
            r.push(i, draw)
        return r.take()


def _reservoir(n: Int, k: Int, label: StringSpan) raises:
    var inputs = List[List[Int]]()
    for v in range(2):
        var draws = _draws(n, k, v)
        assert_equal(_sample[True](n, k, draws), _sample[False](n, k, draws))
        inputs.append(draws^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for slow in [False, True]:
        comptime name = "full" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref data = inputs[j % 2]
                keep(data)
                var values = _sample[slow](n, k, data)
                keep(values)
                check += values[0] + values[k - 1] + k
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _batch(table: AliasSampler, v: Int) raises -> Int:
    var s = 0
    for i in range(257):
        s += table.draw(
            (71 * i + v) % len(table), (97 * i + 13 * v) % table.total()
        )
    return s


def _alias(n: Int, sparse: Bool, label: StringSpan) raises:
    var weights = List[Int](capacity=n)
    for i in range(n):
        weights.append(0 if sparse and i % 7 else 1 + (17 * i) % 31)
    var table = AliasSampler(weights)
    var mass = List[Int](length=n, fill=0)
    for i in range(n):
        var c = table.cell(i)
        mass[i] += c.cut
        mass[c.alias] += table.total() - c.cut
    for i in range(n):
        assert_equal(mass[i], weights[i] * n)
    var turns = max(2, min(128, 65536 // n))
    comptime for reuse in [False, True]:
        comptime name = "reuse" if reuse else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                comptime if reuse:
                    keep(table)
                    check += _batch(table, j % 2)
                else:
                    keep(weights)
                    var built = AliasSampler(weights)
                    check += _batch(built, j % 2)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _sum(values: List[Float64]) -> Float64:
    var s = Float64(0)
    for x in values:
        s += x
    return s


def _interval[
    full: Bool
](x: List[Float64], draws: List[Int]) raises -> Tuple[Float64, Float64]:
    comptime if full:
        var data = List[List[Float64]]()
        var b = len(draws) // len(x)
        for i in range(b):
            var row = List[Float64](capacity=len(x))
            for j in range(len(x)):
                row.append(x[draws[i * len(x) + j]])
            data.append(row^)
        var s = List[Float64]()
        for a in data:
            s.append(_sum(a))
        sort(s)
        return s[b // 4], s[3 * b // 4]
    else:
        return bootstrap_interval(x, draws, _sum, 0.25, 0.75)


def _bootstrap(b: Int, n: Int, label: StringSpan) raises:
    var x = List[Float64]()
    for i in range(n):
        x.append(Float64(3 * i - 7))
    var draws = List[Int]()
    var state = UInt64(20261222)
    for _ in range(b * n):
        state = state * 6364136223846793005 + 1442695040888963407
        draws.append(Int(state >> 32) % n)
    assert_equal(_interval[True](x, draws), _interval[False](x, draws))
    var turns = max(2, min(512, 32768 // (b * n)))
    comptime for full in [False, True]:
        comptime name = "full" if full else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for _ in range(turns):
                keep(draws)
                var (a, c) = _interval[full](x, draws)
                check += Int(a + c)
            report(
                label, b, name, sample, turns, perf_counter_ns() - start, check
            )


def _omit[full: Bool](x: List[Float64]) raises -> List[OmissionEstimate]:
    comptime if full:
        var estimates = List[OmissionEstimate](capacity=len(x))
        for i in range(len(x)):
            var r = RunningStats()
            for j in range(len(x)):
                if i != j:
                    r.update(x[j])
            estimates.append(
                OmissionEstimate(r.mean(), r.population_variance())
            )
        return estimates^
    else:
        return leave_one_out(x)


def _omissions(n: Int, shift: Float64, label: StringSpan) raises:
    var x = List[Float64]()
    for i in range(n):
        x.append(shift + Float64((71 * i) % 23 - 7))
    var a = _omit[True](x)
    var b = _omit[False](x)
    for i in range(n):
        assert_true(
            abs(a[i].mean - b[i].mean)
            <= max(Float64(1e-11), shift * 2.220446049250313e-16)
        )
        assert_true(abs(a[i].variance - b[i].variance) < 1e-10)
    var turns = max(1, min(512, 65536 // (n * n)))
    comptime for full in [False, True]:
        comptime name = "full" if full else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for _ in range(turns):
                keep(x)
                var outp = _omit[full](x)
                keep(outp)
                check += Int(
                    100 * (outp[0].mean - shift + outp[n - 1].variance) + 0.5
                )
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _reservoir(n, 1, "reservoir-one")
        _reservoir(n, min(17, n), "reservoir-small")
        _reservoir(n, max(1, n // 2), "reservoir-half")
        _alias(n, False, "alias-dense")
        _alias(n, True, "alias-sparse")
        if n < 65539:
            _bootstrap(n, 8, "bootstrap-8")
            _bootstrap(n, 64, "bootstrap-64")
    for n in [2, 17, 257, 1025]:
        _omissions(n, 0, "omissions-base")
        _omissions(n, 1 << 44, "omissions-offset")
