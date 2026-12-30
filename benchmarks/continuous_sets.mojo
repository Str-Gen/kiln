"""Separate construction and set algebra from numeric membership counts."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
    count_interval_members,
)
from value_timing import header, measure

comptime _Set = ContinuousIntervalSet[Float64]
comptime _Part = ContinuousInterval[Float64]


def _bounds(i: Int) -> IntervalBounds:
    if i % 4 == 0:
        return IntervalBounds.open
    if i % 4 == 1:
        return IntervalBounds.right_open
    if i % 4 == 2:
        return IntervalBounds.left_open
    return IntervalBounds.closed


def _build(n: Int, shift: Int) -> _Set:
    var s = _Set()
    for i in range(n):
        var x = 4 * i + shift
        s.add(_Part(Float64(x), Float64(x + 3), _bounds(i)))
    return s^


def _edits(n: Int) raises:
    var a = _build(n, 0)
    var b = _build(n, 2)
    var cut = _Part(Float64(n), Float64(3 * n), IntervalBounds.open)
    var reps = max(2, 512 // n)

    def construct() raises {n} -> UInt64:
        var s = _build(n, 0)
        keep(s)
        return UInt64(len(s))

    def remove() raises {a, cut} -> UInt64:
        var s = a.copy()
        s.remove(cut)
        keep(s)
        return UInt64(len(s))

    def common() raises {a, b} -> UInt64:
        var s = a.intersection(b)
        keep(s)
        return UInt64(len(s))

    for sample in range(-2, 7):
        measure(0, n, 0, sample, construct, repetitions=reps)
        measure(1, n, 0, sample, remove, repetitions=reps)
        measure(2, n, 0, sample, common, repetitions=reps)


def _members(n: Int, k: Int) raises:
    var s = _build(k, 0)
    var data = List[Float64](capacity=n + 1)
    for i in range(n + 1):
        data.append(Float64(7919 * i % (4 * k + 1)))
    var points = ImmSpan(data)[1:]
    var expected = count_interval_members(s, points)
    var reps = max(2, 8192 // n)
    comptime for w in [1, 4, 8, 16]:

        def run() raises {s, points} -> UInt64:
            keep(points)
            return UInt64(count_interval_members[w](s, points))

        assert_equal(run(), UInt64(expected))
        for sample in range(-2, 7):
            measure(10 + k, n, w, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        _edits(n)
    for n in [7, 65, 4099, 65539]:
        for k in [1, 4, 8, 9, 65, 1024]:
            _members(n, k)
