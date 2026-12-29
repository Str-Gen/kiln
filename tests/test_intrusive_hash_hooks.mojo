"""Check claims, zero capacity, positional indexing and move-only lifetimes."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false, assert_raises

from datastructures import HashNode, HookError, IntrusiveHash
from lifetime_probe import LifetimeProbe


def test_sizes_and_empty() raises:
    var records = List[HashNode[Int, Int]]()
    for b in [0, -1, Int.min, Int.max]:
        with assert_raises(error=HookError.invalid_range):
            _ = IntrusiveHash(Span(records), buckets=b)
    var empty = IntrusiveHash(Span(records))
    assert_equal(empty.capacity(), 0)
    assert_equal(empty.size(), 0)
    assert_equal(empty.bucket_count(), 8)
    with assert_raises(error=HookError.invalid_index):
        _ = empty.linked(0)
    _ = empty^
    records.append(HashNode(7, 4))
    var index = IntrusiveHash(Span(records), buckets=1)
    assert_equal(index.bucket_count(), 1)
    for i in [Int.min, -1, 1, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = index.key(i)
        with assert_raises(error=HookError.invalid_index):
            _ = index.value(i)
        with assert_raises(error=HookError.invalid_index):
            _ = index.linked(i)
    assert_equal(index.key(0), 7)
    assert_equal(index.value(0), 4)


def test_disjoint_views_and_failed_claims() raises:
    comptime Row = HashNode[String, String, 3]
    var rows = [Row("k", "a"), Row("k", "b"), Row("v", "c")]
    var span = Span(rows)
    var right = IntrusiveHash(span[2:], buckets=11)
    with assert_raises(error=HookError.already_bound):
        _ = IntrusiveHash(span)
    var left = IntrusiveHash(span[:2], buckets=3)
    left.value(1) += "!"
    var moved = right^
    with assert_raises(error=HookError.already_bound):
        _ = IntrusiveHash(span[2:])
    comptime for h in range(3):
        assert_equal(left.bucket_count[h](), 3)
        assert_equal(moved.bucket_count[h](), 11)
        assert_equal(left.size[h](), 0)
        assert_equal(moved.size[h](), 0)
        assert_false(moved.linked[h](0))
    _ = moved^
    _ = left^
    var again = IntrusiveHash(span)
    assert_equal(again.value(1), "b!")
    assert_equal(again.key(2), "v")
    _ = again^
    for i in range(3):
        assert_false(rows[i].bound())
        comptime for h in range(3):
            assert_false(rows[i].linked[h]())


def test_payloads_stay_in_place() raises:
    var moves = ArcPointer(0)
    var destroyed = ArcPointer(List[Int](length=65, fill=0))
    comptime Row = HashNode[Int, LifetimeProbe, 2]
    var records = List[Row]()
    for i in range(65):
        records.append(Row(i % 7, LifetimeProbe(i, destroyed, moves)))
    var addresses = List[Int]()
    for i in range(65):
        addresses.append(Int(Pointer(to=records[i].value)))
    var before = moves[]
    for start in range(66):
        var table = IntrusiveHash(records[start:], buckets=1 + start)
        for i in range(table.capacity()):
            assert_equal(Int(Pointer(to=table.value(i))), addresses[start + i])
            assert_equal(table.key(i), (start + i) % 7)
            assert_equal(table.value(i).id, start + i)
            assert_false(table.linked[0](i))
            assert_false(table.linked[1](i))
    assert_equal(moves[], before)
    assert_equal(destroyed[], List[Int](length=65, fill=0))
    records.clear()
    assert_equal(destroyed[], List[Int](length=65, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
