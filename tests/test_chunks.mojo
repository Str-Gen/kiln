"""Tail policy, source aliasing and direct span control."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import chunks, ViewError


def _check[drop: Bool](data: ImmSpan[Int, _], width: Int) raises:
    var n = len(data)
    var view = chunks[drop](data, width)
    var it = view.__iter__()
    var first = 0
    var i = 0
    while first < n and (not drop or n - first >= width):
        var last = first + min(width, n - first)
        var want = data[first:last]
        assert_equal(it.bounds()[0], len(view) - i)
        var part = next(it)
        assert_equal(part, want)
        assert_equal(view[i], part)
        assert_true(want.unsafe_ptr() == part.unsafe_ptr())
        first = last
        i += 1
    assert_equal(i, len(view))
    for _ in range(2):
        with assert_raises():
            _ = next(it)
        assert_equal(it.bounds()[1].value(), 0)
    for pos in [-1, i, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = view[pos]


def test_short_and_extreme_lengths() raises:
    var data = List[Int]()
    for i in range(68):
        data.append(i + 32)
    for n in range(67):
        for width in [1, 2, 3, 7, 8, 16, 31, 32, 63, 64, 65, 66, Int.max]:
            comptime for drop in [True, False]:
                _check[drop](ImmSpan(data)[1 : n + 1], width)
    for bad in [Int.min, -1, 0]:
        with assert_raises(error=ViewError.invalid_width):
            _ = chunks(ImmSpan(data)[:0], bad)
        with assert_raises(error=ViewError.invalid_width):
            _ = chunks[True](MutSpan(data), bad)


def test_disjoint_writes() raises:
    for n in range(50):
        for width in [1, 2, 5, 16, 29, 100]:
            var values = List[Int](length=n + 2, fill=0)
            var index = 0
            for part in chunks(MutSpan(values)[1 : n + 1], width):
                for i in range(len(part)):
                    part[i] += index + 1
                index += 1
            assert_equal(values[0], 0)
            assert_equal(values[n + 1], 0)
            for i in range(n):
                assert_equal(values[i + 1], 1 + i // width)


@fieldwise_init
struct Item(Movable):
    var id: Int


def test_move_only_elements() raises:
    var items = List[Item]()
    for i in range(7):
        items.append(Item(i))
    var view = chunks[drop_remainder=True](MutSpan(items), 3)
    var second = view[1]
    second[1].id = 87
    assert_equal(view[1][1].id, 87)
    for part in view^:
        part[0].id = 19
    assert_equal(items[0].id, 19)
    assert_equal(items[3].id, 19)
    assert_equal(items[4].id, 87)
    assert_equal(items[6].id, 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
