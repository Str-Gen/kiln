"""Pairs alias consecutive source cells without copying values."""
from std.collections import ImmSpan, MutSpan
from std.iter import zip
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import adjacent_pairs, StridedView, ViewError


def test_pinned_zip() raises:
    var items = List[String]()
    for i in range(72):
        items.append(String("item-") + String(i))
    for n in range(71):
        var data = ImmSpan(items)[1 : n + 1]
        var pairs = adjacent_pairs(data)
        var it = pairs.__iter__()
        var i = 0
        for a, b in zip(data[: max(0, n - 1)], data[min(n, 1) :]):
            var row = next(it)
            assert_equal(row.first(), a)
            assert_equal(row.second(), b)
            assert_true(Pointer(to=row.first()) == Pointer(to=data[i]))
            assert_true(
                Pointer(to=pairs[i].second()) == Pointer(to=data[i + 1])
            )
            i += 1
        assert_equal(len(pairs), i)
        for _ in range(2):
            assert_equal(it.bounds()[0], 0)
            with assert_raises():
                _ = next(it)
        for j in [Int.min, -1, i, Int.max]:
            with assert_raises(error=ViewError.index_out_of_bounds):
                _ = pairs[j]


def test_signed_steps() raises:
    var items = List[Int]()
    for i in range(64):
        items.append(i)
    for n in range(65):
        for step in [1, 2, 3, 7, 31, Int.max]:
            var orig = StridedView(ImmSpan(items)[:n], step, start=min(1, n))
            var source = List[Int]()
            var j = 1
            while j < n:
                source.append(j)
                if step >= n - j:
                    break
                j += step
            for reverse in [False, True]:
                var view = orig.reversed() if reverse else orig.copy()
                var pairs = adjacent_pairs(view)
                var count = 0
                for row in pairs:
                    var index = len(source) - 1 - count if reverse else count
                    assert_equal(row.first(), source[index])
                    assert_equal(
                        row.second(),
                        source[index - 1 if reverse else index + 1],
                    )
                    count += 1
                assert_equal(count, max(0, len(source) - 1))


@fieldwise_init
struct Item(Movable):
    var id: Int


def test_ordered_writes() raises:
    var items = List[Item]()
    for i in range(12):
        items.append(Item(i + 1))
    var odds = StridedView(MutSpan(items), 2).reversed()
    var pairs = adjacent_pairs(odds)
    var a = pairs[0]
    var b = pairs[1].copy()
    a.second().id = 99
    assert_equal(b.first().id, 99)
    a.second().id = 9
    for row in pairs^:
        row.second().id += row.first().id
    var acc = 0
    for i in range(10, -1, -2):
        acc += i + 1
        assert_equal(items[i].id, acc)
        assert_equal(items[i + 1].id, i + 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
