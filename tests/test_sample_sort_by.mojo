"""Stable comparator sorting, including non-comparable and move-only rows."""

from std.collections import MutSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SampleOrder, SampleSortError, sample_sort_by
from lifetime_probe import LifetimeProbe
from sample_order_model import Order, SampleTag, ordered_model


def _check[mode: Int](n: Int, pattern: Int) raises:
    var source = List[SampleTag](capacity=n + 2)
    var state = UInt64(20261230)
    for i in range(-1, n + 1):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int(state >> 33) % 10007
        if pattern == 1:
            key %= 7
        elif pattern == 2:
            key = 3
        elif pattern == 3:
            key = (n - i) // 3
        elif pattern == 4 and i % 23:
            key = 0
        elif pattern >= 5 and i % (n // 64) == n // 128:
            # At the 64 sample midpoints, force a repeated low, middle
            # or high cut. Leave all five ranks among the other keys.
            key = 5 * i + (pattern - 5)
        source.append(SampleTag(key, i))
    var expected = List[SampleTag](capacity=n)
    for i in range(n):
        expected.append(source[i + 1])
    if n < 128:
        ordered_model[mode](expected)
    else:
        sort[stable=True](expected, Order[mode].less)

    for workers in [1, 4]:
        var data = source.copy()
        sample_sort_by[Order[mode]](MutSpan(data)[1 : n + 1], workers=workers)
        assert_equal(data[0].tag, -1)
        assert_equal(data[n + 1].tag, n)
        for i in range(n):
            if (
                data[i + 1].tag != expected[i].tag
                or data[i + 1].key != expected[i].key
            ):
                raise Error("wrong element at ", i, " of ", n)


def test_reference() raises:
    comptime for mode in range(3):
        for n in [0, 1, 2, 7, 17, 127, 4095, 4096, 4099]:
            for pattern in range(5):
                _check[mode](n, pattern)
    _check[0](262151, 0)
    _check[1](131075, 1)
    _check[2](196613, 4)


def test_repeated_cuts() raises:
    for pattern in range(5, 10):
        _check[2](4096, pattern)
    _check[2](262144, 7)


def test_projected_and_failures() raises:
    for stop in range(18):
        var drops = ArcPointer(List[Int](length=17, fill=0))
        var moves = ArcPointer(0)
        var data = List[LifetimeProbe](capacity=17)
        for i in range(17):
            data.append(LifetimeProbe(i, drops, moves))
        var before = moves[]
        var seen = List[Int]()

        def project(item: LifetimeProbe) raises {mut seen, stop} -> SampleTag:
            seen.append(item.id)
            if item.id == stop:
                raise Error("invalid")
            return SampleTag(item.id * 11, item.id)

        if stop < 17:
            with assert_raises(contains="invalid"):
                sample_sort_by[Order[2]](data, key=project, workers=3)
            assert_equal(moves[], before)
            for i in range(17):
                assert_equal(data[i].id, i)
        else:
            sample_sort_by[Order[2]](data, key=project, workers=3)
            var cursor = 0
            for b in range(5):
                for i in range(b, 17, 5):
                    assert_equal(data[cursor].id, i)
                    cursor += 1
        assert_equal(len(seen), min(stop + 1, 17))
        for i in range(len(seen)):
            assert_equal(seen[i], i)
        assert_equal(drops[], List[Int](length=17, fill=0))
        _ = data^
        assert_equal(drops[], List[Int](length=17, fill=1))


def test_small_and_invalid() raises:
    var rows = List[SampleTag]()
    var calls = 0

    def project(item: SampleTag) {mut calls} -> SampleTag:
        calls += 1
        return item

    for n in range(3):
        with assert_raises(error=SampleSortError.invalid_size):
            sample_sort_by[Order[0]](rows, workers=0)
        with assert_raises(contains="SampleSortError.invalid_size"):
            sample_sort_by[Order[0]](rows, key=project, workers=-1)
        sample_sort_by[Order[0]](rows, key=project, workers=Int.max)
        assert_equal(calls, 2 if n == 2 else 0)
        rows.append(SampleTag(n, n))


struct Length(SampleOrder):
    comptime Key = String

    @staticmethod
    def less(a: String, b: String) -> Bool:
        return a.byte_length() < b.byte_length()


def test_nontrivial_keys() raises:
    var original: List[String] = ["aaa", "x", "y", "bbbb", "ab", "xy", "d"]
    var expected = original.copy()
    sort[stable=True](expected, Length.less)
    sample_sort_by[Length](original)
    assert_equal(original, expected)


def test_projected_workers() raises:
    var values = List[Int](capacity=131079)
    for i in range(131079):
        values.append(i)
    var calls = 0

    def project(x: Int) raises {mut calls} -> SampleTag:
        if x != calls:
            raise Error("out of order projection")
        calls += 1
        return SampleTag(x, x)

    sample_sort_by[Order[2]](values, key=project, workers=4)
    assert_equal(calls, len(values))
    var pos = 0
    for b in range(5):
        for i in range(b, len(values), 5):
            if values[pos] != i:
                raise Error("wrong tagged projection")
            pos += 1
    assert_equal(pos, len(values))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
