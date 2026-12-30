"""Check lookup and every bucket against modular arithmetic and a Dict."""

from std.hash import Hasher
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)

from datastructures import HashNode, HookError, IntrusiveHash
from intrusive_hash_model import check_hash


def _identity(x: Int) -> UInt64:
    return UInt64(x)


def test_all_bucket_contents() raises:
    comptime Row = HashNode[Int, Int, 2]
    var rows = List[Row]()
    var keys = List[Int]()
    for i in range(89):
        keys.append((37 * i) % 83)
        rows.append(Row(keys[i], i))
    for b in [1, 2, 3, 5, 16, 29, 128]:
        var table = IntrusiveHash[
            Int, Int, 2, origin_of(rows[0]), _identity, grow=False
        ](Span(rows), buckets=b)
        for bad in [Int.min, -1, b, Int.max]:
            with assert_raises(error=HookError.invalid_index):
                _ = table.bucket_size(bad)
            with assert_raises(error=HookError.invalid_index):
                _ = table.bucket_slots(bad)
        comptime for h in range(2):
            var model = Dict[Int, Int]()
            var arrivals = List[Int]()
            for j in range(len(keys)):
                var i = j if h == 0 else len(keys) - 1 - j
                var key = keys[i]
                if key not in model:
                    model[key] = i
                    arrivals.append(i)
                _ = table.insert[h](i)
                assert_equal(table.find[h](table.key(i)).value(), model[key])
            check_hash[h](table, keys, model)
            for key in range(117):
                assert_equal(table.bucket[h](key), key % b)
                assert_equal(table.find[h](key), model.get(key))
            for bucket in range(b):
                var expected = List[Int]()
                for j in range(len(arrivals), 0, -1):
                    var slot = arrivals[j - 1]
                    if keys[slot] % b == bucket:
                        expected.append(slot)
                var slots = table.bucket_slots[h](bucket)
                assert_equal(table.bucket_size[h](bucket), len(expected))
                for _ in range(2):
                    var seen = List[Int]()
                    for i in slots:
                        seen.append(i)
                    assert_equal(seen, expected)


def test_hash_and_empty_string() raises:
    var rows = List[HashNode[String, Int]]()
    for word in ["", "a", "mølle", "a", "東京", "other"]:
        rows.append(HashNode(word.copy(), len(rows)))
    var table = IntrusiveHash(Span(rows), buckets=7)
    assert_false(table.find(""))
    for i in range(table.capacity()):
        _ = table.insert(i)
    for word in ["", "a", "mølle", "東京", "other", "missing"]:
        assert_equal(table.bucket(word), Int(hash(word) % 7))
    assert_equal(table.find("").value(), 0)
    assert_equal(table.find("a").value(), 1)
    assert_false(table.find("missing"))
    table.clear()
    for j in range(7):
        assert_equal(table.bucket_size(j), 0)
        var count = 0
        for _ in table.bucket_slots(j):
            count += 1
        assert_equal(count, 0)


@fieldwise_init
struct _Key(Equatable, Hashable, Movable):
    var rank: Int
    var hashes: ArcPointer[Int]
    var comparisons: ArcPointer[Int]

    def __hash__(self, mut hasher: Some[Hasher]):
        self.rank.__hash__(hasher)

    def __eq__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.rank == other.rank


def _digest(key: _Key) -> UInt64:
    key.hashes[] += 1
    return UInt64(key.rank % 17)


def test_move_only_keys_and_digest_filter() raises:
    var hashes = ArcPointer(0)
    var comparisons = ArcPointer(0)
    var rows = List[HashNode[_Key, Int]]()
    for i in range(51):
        rows.append(HashNode(_Key(i, hashes, comparisons), i))
    var table = IntrusiveHash[
        _Key, Int, 1, origin_of(rows[0]), _digest, grow=False
    ](Span(rows), buckets=1)
    for i in range(51):
        assert_true(table.insert(i))
    assert_equal(hashes[], 51)
    comparisons[] = 0
    assert_false(table.find(_Key(51, hashes, comparisons)))
    assert_equal(hashes[], 52)
    assert_equal(comparisons[], 3)
    assert_equal(table.find(_Key(34, hashes, comparisons)).value(), 34)
    assert_equal(comparisons[], 4)
    assert_equal(hashes[], 53)
    assert_equal(table.bucket_size(0), 51)
    table.unlink(34)
    table.clear()
    assert_equal(comparisons[], 4)
    assert_equal(hashes[], 53)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
