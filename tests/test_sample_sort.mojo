"""Tagged stable order against the pinned merge sort and explicit witnesses."""
from std.collections import MutSpan
from std.math import nan, inf
from std.memory import ArcPointer, bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SampleSortError, sample_sort
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Tag(ImplicitlyCopyable):
    var key: Int32
    var index: Int


def _key(row: Tag) -> Int32:
    return row.key


def _rows(n: Int, mode: Int) -> List[Tag]:
    var x = UInt64(20261230)
    var rows = List[Tag](capacity=n)
    for i in range(n):
        x = x * 6364136223846793005 + 1442695040888963407
        var item = Int32(x >> 32)
        if mode == 1:
            item = Int32((x >> 33) % 5)
        elif mode == 2:
            item = Int32(3)
        elif mode == 3:
            item = Int32((n - i) // 3)
        elif mode == 4:
            item = Int32(i // 3)
        elif mode == 5 and i % 23:
            item = Int32(0)
        rows.append(Tag(item, i))
    return rows^


def _compare[
    desc: Bool, width: Int
](original: List[Tag], expected: List[Tag], workers: Int) raises:
    var actual = original.copy()
    sample_sort[descending=desc, width=width](actual, _key, workers=workers)
    assert_equal(len(actual), len(expected))
    for i in range(len(expected)):
        if (
            actual[i].index != expected[i].index
            or actual[i].key != expected[i].key
        ):
            raise Error("stable order mismatch at " + String(i))


def _test[desc: Bool](n: Int, mode: Int) raises:
    var original = _rows(n, mode)
    var expected = original.copy()

    def before(a: Tag, b: Tag) -> Bool:
        return a.key > b.key if desc else a.key < b.key

    sort[stable=True](expected, before)
    _compare[desc, 1](original, expected, 1)
    _compare[desc, simd_width_of[Int32]()](original, expected, 4)
    if n >= 131072:
        _compare[desc, 4](original, expected, 2)
        _compare[desc, 8](original, expected, 3)


def test_pinned_stability() raises:
    for n in [0, 1, 7, 31, 32, 33, 255, 256, 257, 4095, 4096, 4097, 16387]:
        for mode in range(6):
            _test[False](n, mode)
            _test[True](n, mode)
    _test[True](131073, 3)
    _test[False](262147, 0)
    _test[True](262147, 5)
    _test[False](262147, 1)


def test_primitives() raises:
    var ints: List[Int] = [8, 3, 7, -4, Int.min, Int.max, 0]
    sample_sort(ints, workers=Int.max)
    assert_equal(ints, [Int.min, -4, 0, 3, 7, 8, Int.max])
    var floats: List[Float64] = [
        0.0,
        inf[.float64](),
        -0.0,
        -inf[.float64](),
        3.0,
    ]
    sample_sort[descending=True](floats)
    assert_equal(floats[0], inf[.float64]())
    assert_equal(floats[1], 3.0)
    assert_equal(bitcast[.uint64](floats[2]), UInt64(0))
    assert_equal(bitcast[.uint64](floats[3]), UInt64(1) << 63)
    assert_equal(floats[4], -inf[.float64]())
    floats[3] = nan[.float64]()
    with assert_raises(error=SampleSortError.unordered_key):
        sample_sort(floats, workers=2)
    assert_equal(floats[0], inf[.float64]())
    var bytes = List[UInt8](capacity=9000)
    for i in range(8201):
        bytes.append(UInt8(3 * i + 17))
    var expected = bytes.copy()
    sort[stable=True](MutSpan(expected)[1:8200])
    comptime for width in [1, 2, 4, 8, 16, 32, 64]:
        var actual = bytes.copy()
        sample_sort[width=width](MutSpan(actual)[1:8200])
        assert_equal(actual, expected)


def test_wide_direct_and_small_projection() raises:
    var values = List[UInt64](capacity=131079)
    for i in range(131079):
        values.append(UInt64(i) * 11400714819323198485)
    var expected = values.copy()
    sort[stable=True](expected)
    sample_sort[width=4](values, workers=2)
    assert_equal(values, expected)
    var called = 0

    def counted(x: Int) {mut called} -> Int64:
        called += 1
        return Int64(x)

    var tiny = List[Int]()
    sample_sort(tiny, counted)
    tiny.append(1)
    sample_sort(tiny, counted)
    assert_equal(called, 0)
    tiny.append(2)
    sample_sort(tiny, counted)
    assert_equal(called, 2)
    with assert_raises(contains="invalid_size"):
        sample_sort(tiny, counted, workers=0)
    assert_equal(called, 2)


def test_failures() raises:
    for bad in [0, -1, Int.min]:
        var empty = List[UInt32]()
        with assert_raises(error=SampleSortError.invalid_size):
            sample_sort(empty, workers=bad)
    for stop in range(11):
        var rows = _rows(11, 0)
        var calls = 0

        def fail(row: Tag) raises {mut calls, stop} -> Int32:
            calls += 1
            if row.index == stop:
                raise Error("failed projection")
            return row.key

        with assert_raises(contains="failed projection"):
            sample_sort(rows, fail, workers=2)
        assert_equal(calls, stop + 1)
        for i in range(len(rows)):
            assert_equal(rows[i].index, i)


def test_move_only() raises:
    var n = 8201
    var drops = ArcPointer(List[Int](length=n, fill=0))
    var moves = ArcPointer(0)
    var records = List[LifetimeProbe](capacity=n)
    for i in range(n):
        records.append(LifetimeProbe(i, drops, moves))
    var calls = 0

    def key(item: LifetimeProbe) raises {mut calls} -> UInt16:
        if item.id != calls:
            raise Error("wrong projection order")
        calls += 1
        return UInt16(item.id % 17)

    sample_sort[width=8](records, key, workers=4)
    assert_equal(calls, n)
    var next = 0
    for k in range(17):
        for i in range(k, n, 17):
            assert_equal(records[next].id, i)
            assert_equal(drops[][i], 0)
            next += 1
    _ = records^
    for i in range(n):
        assert_equal(drops[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
