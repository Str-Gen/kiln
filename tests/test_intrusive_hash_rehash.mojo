"""Exercise resizing across collisions, active hooks and detached records."""

from std.hash import Hasher
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true

from datastructures import HashNode, HookError, IntrusiveHash
from intrusive_hash_model import check_hash
from lifetime_probe import LifetimeProbe


def _identity(x: Int) -> UInt64:
    return UInt64(x)


def _collide(x: Int) -> UInt64:
    return UInt64.max


def _orders[
    h: Int
](table: IntrusiveHash[Int, Int, 2, _, _, grow=_]) raises -> List[Int]:
    var slots = List[Int]()
    for group in range(table.bucket_count[h]()):
        for slot in table.bucket_slots[h](group):
            slots.append(slot)
        slots.append(-1)
    return slots^


def _resize[digest: def(Int) thin -> UInt64]() raises:
    comptime Row = HashNode[Int, Int, 2]
    var rows = List[Row]()
    var keys = List[Int]()
    for i in range(67):
        keys.append((37 * i) % 59)
        rows.append(Row(keys[i], i))
    var table = IntrusiveHash[
        Int, Int, 2, origin_of(rows[0]), digest, grow=False
    ](Span(rows), buckets=7)
    var primary = Dict[Int, Int]()
    var other = Dict[Int, Int]()
    for i in range(59):
        if i % 3:
            assert_true(table.insert[0](i))
            primary[keys[i]] = i
        if i % 5:
            assert_true(table.insert[1](i))
            other[keys[i]] = i
    var frozen = _orders[1](table)
    for a in range(1, 16):
        for b in range(1, 16):
            table.rehash[0](a)
            var previous = _orders[0](table)
            table.rehash[0](b)
            if a == b:
                assert_equal(_orders[0](table), previous)
            assert_equal(table.bucket_count[0](), b)
            assert_equal(table.bucket_count[1](), 7)
            assert_equal(_orders[1](table), frozen)
            check_hash[0](table, keys, primary)
            check_hash[1](table, keys, other)
            for i in range(62):
                assert_equal(table.find[0](i), primary.get(i))
                assert_equal(table.find[1](i), other.get(i))
                assert_equal(table.bucket[0](i), Int(digest(i) % UInt64(b)))
            var slot = (a * 17 + b * 3) % 59
            if keys[slot] in primary:
                table.unlink[0](slot)
                _ = primary.pop(keys[slot])
            else:
                assert_true(table.insert[0](slot))
                primary[keys[slot]] = slot
    table.rehash[1](1)
    check_hash[0](table, keys, primary)
    check_hash[1](table, keys, other)


def test_all_small_bucket_pairs() raises:
    _resize[_identity]()
    _resize[_collide]()


def test_empty_and_rejected_counts() raises:
    var rows = List[HashNode[Int, Int]]()
    var table = IntrusiveHash(Span(rows), buckets=1)
    table.rehash(4097)
    assert_equal(table.size(), 0)
    assert_equal(table.bucket_count(), 4097)
    table.rehash(1)
    assert_equal(table.bucket_size(0), 0)
    _ = table^
    rows.append(HashNode(7, 42))
    var next = IntrusiveHash(Span(rows), buckets=13)
    _ = next.insert(0)
    for bad in [-1, Int.min, Int.max, 0]:
        with assert_raises(error=HookError.invalid_range):
            next.rehash(bad)
        assert_equal(next.bucket_count(), 13)
        assert_equal(next.find(7).value(), 0)
        assert_equal(next.size(), 1)


@fieldwise_init
struct _Key(Equatable, Hashable, Movable):
    var rank: Int
    var calls: ArcPointer[Int]

    def __eq__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.rank == other.rank

    def __hash__(self, mut hasher: Some[Hasher]):
        self.rank.__hash__(hasher)


def _digest(key: _Key) -> UInt64:
    key.calls[] += 1
    return UInt64(key.rank % 13)


def test_cached_hashes_and_record_stability() raises:
    var calls = ArcPointer(0)
    var moves = ArcPointer(0)
    var drops = ArcPointer(List[Int](length=129, fill=0))
    var rows = List[HashNode[_Key, LifetimeProbe]]()
    var addresses = List[Int]()
    for i in range(129):
        rows.append(HashNode(_Key(i, calls), LifetimeProbe(i, drops, moves)))
    for i in range(129):
        addresses.append(Int(Pointer(to=rows[i].value)))
    var before = moves[]
    var table = IntrusiveHash[
        _Key, LifetimeProbe, 1, origin_of(rows[0]), _digest
    ](Span(rows), buckets=1)
    for i in range(129):
        assert_true(table.insert(i))
    calls[] = 0
    for b in [1, 2, 128, 32767, 1, 17, 256]:
        table.rehash(b)
        for i in range(129):
            assert_true(table.linked(i))
            assert_equal(table.value(i).id, i)
            assert_equal(Int(Pointer(to=table.value(i))), addresses[i])
            assert_equal(drops[][i], 0)
        assert_equal(calls[], 0)
        assert_equal(moves[], before)
    _ = table^
    rows.clear()
    assert_equal(drops[], List[Int](length=129, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
