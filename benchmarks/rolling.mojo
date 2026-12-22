"""Online windows versus complete reconstruction."""

from std.testing import assert_equal
from std.benchmark import keep
from std.time import perf_counter_ns
from std.collections import Set
from datastructures import (
    TimeWindowSum,
    SlidingDistinct,
    SlidingMedian,
    SlidingExtrema,
)
from timing import header, report


def _series(n: Int, mode: Int, v: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 0:
            a.append(Int(state >> 48) - 32768)
        elif mode == 1:
            a.append(Int(state >> 61) - 4)
        elif mode == 2:
            a.append(i + v)
        else:
            a.append((1 if (i + v) % 2 else -1) * (i % 31))
    return a^


def _measure(
    n: Int,
    width: Int,
    mode: Int,
    label: StringSpan,
    online: Some[def(List[Int], Int) raises -> Int],
    model: Some[def(List[Int], Int) raises -> Int],
) raises:
    var inputs = List[List[Int]]()
    for v in range(2):
        var data = _series(n, mode, v)
        assert_equal(online(data, width), model(data, width))
        inputs.append(data^)
    var turns = max(2, min(4096, 4096 // n))
    comptime for slow in [False, True]:
        comptime name = "rebuild" if slow else "scalar"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                ref data = inputs[j % 2]
                keep(data)
                check += model(data, width) if slow else online(data, width)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _extrema(data: List[Int], width: Int) raises -> Int:
    var w = SlidingExtrema[Int](width)
    var result = 0
    for x in data:
        var pair = w.push(x)
        result += (
            pair.low.value + pair.high.value + pair.low.index + pair.high.index
        )
    return result


def _scan(data: List[Int], width: Int) raises -> Int:
    var result = 0
    for i in range(len(data)):
        var first = max(0, i + 1 - width)
        var low = first
        var high = first
        for j in range(first + 1, i + 1):
            if data[j] < data[low]:
                low = j
            if data[high] < data[j]:
                high = j
        result += data[low] + data[high] + low + high
    return result


def _median(data: List[Int], width: Int) raises -> Int:
    var w = SlidingMedian[Int](width)
    var result = 0
    for x in data:
        var pair = w.push(x)
        result += pair.lower + pair.upper
    return result


def _sorted_median(data: List[Int], width: Int) raises -> Int:
    var result = 0
    var buffer = List[Int](capacity=width)
    for i in range(len(data)):
        buffer.clear()
        buffer.extend(data[max(0, i + 1 - width) : i + 1])
        sort(buffer)
        result += buffer[(len(buffer) - 1) // 2] + buffer[len(buffer) // 2]
    return result


def _distinct(data: List[Int], width: Int) raises -> Int:
    var w = SlidingDistinct[Int](width)
    var result = 0
    for x in data:
        result += w.push(x)
    return result


def _sets(data: List[Int], width: Int) raises -> Int:
    var result = 0
    for i in range(len(data)):
        var keys = Set[Int]()
        for j in range(max(0, i + 1 - width), i + 1):
            keys.add(data[j])
        result += len(keys)
    return result


def _time_sum(data: List[Int], duration: Int) raises -> Int:
    var w = TimeWindowSum(duration)
    var result = 0
    for i in range(len(data)):
        var now = i // 3 + 1000 * (i // 257)
        result += Int(w.push(now, data[i]))
    return result


def _time_rebuild(data: List[Int], duration: Int) raises -> Int:
    var result = 0
    for i in range(len(data)):
        var low = i // 3 + 1000 * (i // 257) - duration
        var j = i
        while j >= 0 and j // 3 + 1000 * (j // 257) >= low:
            result += data[j]
            j -= 1
    return result


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _measure(n, 1, 0, "extrema-single", _extrema, _scan)
        _measure(n, 31, 1, "extrema-ties", _extrema, _scan)
        _measure(n, 255, 0, "extrema-random", _extrema, _scan)
        _measure(n, 255, 2, "extrema-sorted", _extrema, _scan)

    for n in [1, 17, 257, 4097]:
        _measure(n, 1, 0, "median-single", _median, _sorted_median)
        _measure(n, 31, 1, "median-ties", _median, _sorted_median)
        _measure(n, 256, 0, "median-random", _median, _sorted_median)
        _measure(n, 256, 2, "median-sorted", _median, _sorted_median)

    for n in [1, 17, 257, 4097]:
        _measure(n, 1, 0, "distinct-single", _distinct, _sets)
        _measure(n, 31, 1, "distinct-ties", _distinct, _sets)
        _measure(n, 256, 0, "distinct-random", _distinct, _sets)
        _measure(n, 256, 2, "distinct-sorted", _distinct, _sets)

    for n in [1, 17, 257, 4097, 65539]:
        _measure(n, 0, 0, "time-zero", _time_sum, _time_rebuild)
        _measure(n, 17, 1, "time-short", _time_sum, _time_rebuild)
        _measure(n, 100, 0, "time-burst", _time_sum, _time_rebuild)
