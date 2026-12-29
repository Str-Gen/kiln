"""Direct dereferences are the reference model for borrowed owner ranges."""

from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_raises

from datastructures import IntSum, ViewError, inclusive_scan, indirected
from lifetime_probe import LifetimeProbe


def test_unique_order_and_bounds() raises:
    var data = List[OwnedPointer[Int]]()
    var empty = indirected(data)
    assert_equal(len(empty), 0)
    var count = 0
    for _ in empty:
        count += 1
    assert_equal(count, 0)
    with assert_raises(error=ViewError.index_out_of_bounds):
        _ = empty[0]
    for i in range(41):
        data.append(OwnedPointer((i * 13) % 17))
    data.reverse()
    var values = indirected(data[2:39])
    var copy = values.copy()
    assert_equal(len(values), 37)
    for i in [-1, 37, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = values[i]
    var it = iter(values)
    var sums = inclusive_scan[IntSum](it)
    var total = 0
    var i = 0
    for x in copy:
        assert_equal(x, data[i + 2][])
        assert_equal(values[i], x)
        total += x
        assert_equal(sums[i], total)
        i += 1
    assert_equal(i, 37)


def test_repeated_shared_owners() raises:
    var pool = List[ArcPointer[String]]()
    for i in range(3):
        pool.append(ArcPointer(String(i)))
    for n in range(7):
        for mask in range(3**n):
            var order = List[ArcPointer[String]]()
            var code = mask
            for _ in range(n):
                order.append(pool[code % 3])
                code //= 3
            var values = indirected(order)
            var cursor = iter(values)
            var i = 0
            for x in values:
                assert_equal(cursor.bounds()[0], n - i)
                assert_equal(cursor.__next__(), x)
                assert_equal(x, order[i][])
                assert_equal(values[i], x)
                i += 1
            assert_equal(i, n)
            assert_equal(cursor.bounds()[0], 0)


def test_owned_move_only() raises:
    var destroyed = ArcPointer(List[Int](length=7, fill=0))
    var moves = ArcPointer(0)
    var owners = List[OwnedPointer[LifetimeProbe]]()
    for i in range(7):
        owners.append(OwnedPointer(LifetimeProbe(i, destroyed, moves)))
    var before = moves[]
    var items = indirected(owners)
    var i = 0
    for x in items:
        assert_equal(x.id, i)
        assert_equal(items[i].id, owners[i][].id)
        i += 1
    assert_equal(i, 7)
    assert_equal(moves[], before)
    owners.clear()
    assert_equal(destroyed[], List[Int](length=7, fill=1))


def test_shared_move_only() raises:
    var destroyed = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var a = ArcPointer(LifetimeProbe(0, destroyed, moves))
    var b = ArcPointer(LifetimeProbe(1, destroyed, moves))
    var owners: List[ArcPointer[LifetimeProbe]] = [b, a, b^, a^]
    var before = moves[]
    var view = indirected(owners)
    var ids = List[Int]()
    for x in view:
        ids.append(x.id)
    assert_equal(ids, [1, 0, 1, 0])
    assert_equal(view[1].id, view[3].id)
    assert_equal(destroyed[], [0, 0])
    assert_equal(moves[], before)
    owners.clear()
    assert_equal(destroyed[], [1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
