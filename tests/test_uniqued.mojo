"""Retain the first representative of each adjacent run on demand."""

from std.collections import ImmSpan
from std.math import nan
from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import adjacent_runs, StridedView, uniqued, unique_lanes


def test_runs_exhaustive() raises:
    var count = 1
    for n in range(8):
        for code in range(count):
            var x = code
            var data = List[Int]()
            var expected = List[Int]()
            for i in range(n):
                if i == 0 or data[i - 1] != x % 3:
                    expected.append(x % 3)
                data.append(x % 3)
                x //= 3
            var a = ImmSpan(data)
            var scalar = uniqued(a)
            assert_equal(scalar.collect(), expected)
            var runs = adjacent_runs[4](a)
            assert_equal(len(runs), len(expected))
            for j in range(len(runs)):
                assert_equal(runs[j].representative, expected[j])
            comptime for w in [1, 2, 4, 8]:
                var it = unique_lanes[w](a)
                assert_equal(it.collect(), expected)
        count *= 3


def test_long_runs_and_alignment() raises:
    for size in [1, 2, 3, 7, 8, 15, 16, 31, 32, 63, 64, 65, 257, 600]:
        var data: List[UInt8] = [1]
        for i in range(523):
            data.append(UInt8(i // size % 3))
        data.append(2)
        for n in [64, 65, 66, 257, 519, 523]:
            var a = ImmSpan(data)[1 : n + 1]
            var heads = List[UInt8]()
            for run in adjacent_runs(a):
                heads.append(run.representative)
            comptime for w in [1, 8, 16, 32, 64]:
                var it = unique_lanes[w](a)
                for i in range(min(7, len(heads))):
                    assert_equal(next(it), heads[i])
                assert_equal(it.collect(), heads[min(7, len(heads)) :])
                with assert_raises():
                    _ = next(it)
                assert_equal(len(it.collect()), 0)
            var v = StridedView[UInt8, _](a, 2).reversed()
            var reverse = uniqued(v)
            var packed = unique_lanes[32](v)
            assert_equal(packed.collect(), reverse.collect())


def test_nan_and_zero() raises:
    var x = nan[.float64]()
    var y = bitcast[.float64](UInt64(0xFFF8000000000032))
    var values: List[Float64] = [-0.0, 0.0, x, x, y, 0.0, -0.0, 1.0, 1.0]
    var expected: List[Float64] = [-0.0, x, x, y, 0.0, 1.0]
    var scalar = uniqued(ImmSpan(values))
    var simple = scalar.collect()
    assert_equal(len(simple), len(expected))
    comptime for w in [1, 2, 4, 8, 16]:
        var it = unique_lanes[w](ImmSpan(values))
        var seen = it.collect()
        assert_equal(len(seen), len(expected))
        for i in range(len(expected)):
            assert_equal(
                bitcast[.uint64](seen[i]), bitcast[.uint64](expected[i])
            )
            assert_equal(
                bitcast[.uint64](simple[i]), bitcast[.uint64](expected[i])
            )


@fieldwise_init
struct _Entry(Copyable, Movable):
    var id: Int
    var copies: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.copies = copy.copies
        self.copies[][self.id] += 1


def test_lazy_calls_and_copies() raises:
    var copies = ArcPointer[List[Int]](List[Int](length=9, fill=0))
    var data = List[_Entry]()
    for i in range(9):
        data.append(_Entry(i, copies))
    var calls = List[Int]()

    def same(a: _Entry, b: _Entry) {mut calls} -> Bool:
        calls.append(10 * a.id + b.id)
        return a.id // 3 == b.id // 3

    var it = uniqued(ImmSpan(data), same^)
    assert_equal(len(calls), 0)
    assert_equal(next(it).id, 0)
    assert_equal(len(calls), 0)
    assert_equal(next(it).id, 3)
    assert_equal(calls, [1, 12, 23])
    assert_equal(copies[], [1, 0, 0, 1, 0, 0, 0, 0, 0])
    var rest = it.collect()
    assert_equal(len(rest), 1)
    assert_equal(rest[0].id, 6)
    assert_equal(calls, [1, 12, 23, 34, 45, 56, 67, 78])
    assert_equal(copies[], [1, 0, 0, 1, 0, 0, 1, 0, 0])


def test_neighbor_rule() raises:
    var data: List[Int] = [0, 1, 2, 3, 11, 12, 13, 0, 0, 2]
    var v = StridedView[Int, _](ImmSpan(data), 1)

    def close(a: Int, b: Int) -> Bool:
        return abs(a - b) <= 1

    var it = uniqued(v, close)
    assert_equal(it.collect(), [0, 11, 0, 2])
    var words: List[String] = ["aa", "aa", "bb", "aa"]
    var keep = uniqued(ImmSpan(words))
    var expected: List[String] = ["aa", "bb", "aa"]
    assert_equal(keep.collect(), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
