"""Replay draws against native reference constructions."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _reservoir(n, 1, "reservoir-one")
        _reservoir(n, min(17, n), "reservoir-small")
        _reservoir(n, max(1, n // 2), "reservoir-half")
