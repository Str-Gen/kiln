"""A growing floating grid keeps its old, once-rounded boundaries."""

from std.math import inf, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import (
    GrowingRegularAxis as Axis,
    GrowingHistogram,
    HistogramError as Failure,
)


def test_neighbors_and_precise_edges() raises:
    for s in [Float64(0.1), Float64(0.25), Float64(0.001), Float64(1.7)]:
        var anchor = Float64(7.3)
        var a = Axis(anchor, s, 5)
        assert_equal(a.step(), s)
        assert_false(a.has_underflow())
        assert_false(a.has_overflow())
        var original = List[Float64]()
        for j in range(len(a) + 1):
            original.append(a.edge(j))
        var previous = 0
        for k in [-25, 31, -99, 161, -655, 997]:
            var x = Float64(k).fma(s, anchor)
            var hit = a.update(x)
            assert_equal(a.index(x), hit.index)
            assert_equal(a.edge(hit.index), x)
            previous += max(hit.shift, 0)
            for i in range(len(original)):
                assert_equal(a.edge(previous + i), original[i])
            for i in range(len(a) + 1):
                var point = a.edge(i)
                assert_equal(a.index(point), i)
                assert_equal(a.index(nextafter(point, -inf[.float64]())), i - 1)
                assert_equal(a.index(nextafter(point, inf[.float64]())), i)


def test_relocation_with_sorted_edges() raises:
    var origin = Float64(-0.15)
    var step = Float64(0.1)
    var h = GrowingHistogram[Axis](Axis(origin, step, 1), 256)
    var edges = List[Float64]()
    for k in range(-120, 121):
        edges.append(Float64(k).fma(step, origin))
    var counts = List[UInt64](length=240, fill=0)
    var first = 120
    var stop = 121
    for j in range(1500):
        var x = Float64((103 * j) % 2161 - 1080) / 100
        var k = 0
        while x >= edges[k + 1]:
            k += 1
        counts[k] += UInt64(j % 7)
        var s = h.fill(x, UInt64(j % 7))
        assert_equal(s.shift, max(first - k, 0) - max(k + 1 - stop, 0))
        first = min(k, first)
        stop = max(k + 1, stop)
        assert_equal(s.index, k - first)
        assert_equal(len(h), stop - first)
        assert_equal(h.axis().edge(0), edges[first])
        assert_equal(h.axis().edge(len(h)), edges[stop])
        for i in range(len(h)):
            assert_equal(h.at(i), counts[first + i])


def test_extreme_regular_bins() raises:
    var a = Axis(-1e308, 8e307, 3)
    # x-origin exceeds binary64 although x is in the third bin.
    assert_equal(a.index(1.1e308), 2)
    assert_equal(a.update(1.2e308).shift, 0)
    with assert_raises(error=Failure.storage_bounds):
        _ = a.update(1.6e308)
    assert_equal(len(a), 3)
    var tiny = bitcast[.float64](UInt64(1))
    var b = Axis(-tiny, tiny, 2)
    assert_equal(b.index(-0.0), 1)
    assert_equal(b.update(4 * tiny).shift, -4)
    assert_equal(b.update(-4 * tiny).shift, 3)
    for k in range(-4, 5):
        assert_equal(b.index(Float64(k) * tiny), k + 4)


def test_regular_errors() raises:
    for s in [0.0, -0.5, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=Failure.invalid_axis):
            _ = Axis(1, s, 3)
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(1e30, 1, 2)
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(1e308, 1e308, 1)
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(0, 1, 0)
    with assert_raises(error=Failure.invalid_axis):
        _ = Axis(0, 1, (1 << 51) + 1)
    var a = Axis(-1, 0.5, 4)
    for i in [-1, 5]:
        with assert_raises(error=Failure.invalid_index):
            _ = a.edge(i)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=Failure.invalid_axis):
            _ = a.update(bad)
    for far in [Float64(-1e308), Float64(1e308), Float64(-4), Float64(5)]:
        with assert_raises(error=Failure.storage_bounds):
            _ = a.update(far, 6)
    assert_equal(len(a), 4)
    assert_equal(a.edge(0), -1.0)
    assert_equal(a.edge(4), 1.0)
    assert_equal(a.index(nan[.float64]()), 4)


def test_exact_integer_edges() raises:
    for n in range(1, 513):
        var a = Axis(0, 1, n)
        for k in range(n + 1):
            assert_equal(a.index(Float64(k)), k)
            var b = a.copy()
            var hit = b.update(Float64(k))
            assert_equal(hit.index, k)
            assert_equal(hit.shift, -1 if k == n else 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
