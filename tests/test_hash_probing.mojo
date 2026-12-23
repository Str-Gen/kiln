"""Exercise metadata probing against the scalar layout, Dict and Set."""

from std.collections import Set
from std.hash import Hasher
from std.memory import ArcPointer
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import HashMap, HashSet


def _identity(x: Int) -> UInt64:
    return UInt64(x)


def _cluster(x: Int) -> UInt64:
    # Equal home positions, with both matching and different fingerprints.
    return (UInt64(x % 11) << 32) | 0xFFFFFFFF


def _same_hash(x: Int) -> UInt64:
    return UInt64.max


def _discard(k: Int, v: Int) -> Bool:
    return False


def _keep(k: Int, v: Int) -> Bool:
    return (k + v) % 3 != 1


def _sequence[width: Int, digest: def(Int) thin -> UInt64]() raises:
    var grouped = HashMap[Int, Int, digest, width]()
    var scalar = HashMap[Int, Int, digest]()
    var keys = HashSet[Int, digest, width]()
    var reference = Dict[Int, Int]()
    var unique = Set[Int]()
    assert_equal(grouped.capacity(), 0)
    assert_true(not grouped.contains(1))
    assert_true(not keys.remove(1))
    var state = UInt64(20261223)
    for i in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 29) % 193)
        var v = Int(state >> 32)
        var found = k in reference
        assert_equal(k in grouped, found)
        assert_equal(k in keys, k in unique)
        if found:
            assert_equal(grouped.get(k).value(), reference[k])
            assert_equal(keys.get(k).value(), k)
        else:
            assert_true(not grouped.get(k))
            assert_true(not keys.get(k))
        if (state >> 9) % 5 < 3:
            assert_equal(grouped.insert(k, v), not found)
            assert_equal(scalar.insert(k, v), not found)
            assert_equal(keys.insert(k), not found)
            reference[k] = v
            unique.add(k)
        else:
            assert_equal(grouped.remove(k), found)
            assert_equal(scalar.remove(k), found)
            assert_equal(keys.remove(k), found)
            if found:
                _ = reference.pop(k)
                unique.remove(k)
        if i % 127 == 0:
            var count = Int((state >> 3) % 500)
            grouped.reserve(count)
            scalar.reserve(count)
            keys.reserve(count)
        if i % 241 == 0:
            var before = grouped.entries()
            assert_equal(grouped.retain(_keep), scalar.retain(_keep))
            for pair in before:
                if not _keep(pair.key, pair.value):
                    _ = reference.pop(pair.key)
                    assert_true(keys.remove(pair.key))
                    unique.remove(pair.key)
            assert_equal(grouped.tombstones(), 0)
        if i % 607 == 0:
            grouped.clear()
            scalar.clear()
            keys.clear()
            reference.clear()
            unique.clear()
        assert_equal(len(grouped), len(reference))
        assert_equal(len(keys), len(unique))
        assert_equal(grouped.capacity(), scalar.capacity())
        assert_equal(grouped.tombstones(), scalar.tombstones())
        if i % 113 == 0:
            for j in range(193):
                assert_equal(grouped.contains(j), j in reference)
                assert_equal(keys.contains(j), j in unique)
                if j in reference:
                    assert_equal(grouped.borrow_value(j), reference[j])
    var saved = grouped.copy()
    var saved_keys = keys.copy()
    assert_equal(grouped.retain(_discard), len(reference))
    assert_equal(grouped.capacity(), 0)
    keys.clear()
    for key in unique:
        assert_equal(saved.get(key).value(), reference[key])
        assert_true(key in saved_keys)


def test_dict_and_set_sequences() raises:
    comptime for width in [1, 8, 16, 32, 64]:
        _sequence[width, _cluster]()
    _sequence[simd_width_of[UInt8](), _identity]()


def _wraparound[width: Int]() raises:
    # The first slot is the last in the allocation. Repeated, identical
    # hashes force comparisons in every wrapped lane and across groups.
    var m = HashMap[Int, Int, _same_hash, width]()
    m.reserve(127)
    for i in range(125):
        assert_true(m.insert(i, i))
    for k in range(0, 100, 2):
        assert_true(m.remove(k))
    assert_equal(m.tombstones(), 50)
    for k in range(101, 125):
        assert_true(not m.insert(k, k + 1))
        assert_equal(m.borrow_value(k), k + 1)
    assert_equal(m.tombstones(), 50)
    for k in range(0, 100, 2):
        assert_true(m.insert(k, k))
    assert_equal(m.tombstones(), 0)
    assert_true(not m.contains(126))
    for i in range(125):
        assert_equal(m.get(i).value(), i + Int(i >= 101))
    with assert_raises():
        m.reserve(Int.max)
    with assert_raises():
        m.reserve(-1)
    assert_equal(len(m), 125)
    assert_equal(m.get(124).value(), 125)
    m.clear()
    assert_equal(m.capacity(), 256)
    for i in range(125):
        assert_true(not m.contains(i))


def test_same_hash_wraparound() raises:
    comptime for width in [8, 16, 32, 64]:
        _wraparound[width]()


def test_cleanup_after_tombstone_churn() raises:
    var m = HashMap[Int, Int, _identity, 64]()
    m.reserve(64)
    for k in range(64):
        assert_true(m.insert(k, k))
    for k in range(64):
        assert_true(m.remove(k))
    for k in range(64, 96):
        assert_true(m.insert(k, k))
    assert_equal(m.tombstones(), 64)
    assert_true(m.insert(96, 96))
    assert_equal(m.capacity(), 128)
    assert_equal(m.tombstones(), 0)
    for k in range(97):
        assert_equal(m.contains(k), k >= 64)


def _text_hash(key: String) -> UInt64:
    return UInt64.max


def test_owned_values_and_growth() raises:
    var m = HashMap[String, List[String], _text_hash, 32]()
    for k in range(40):
        assert_true(m.insert(String(k), [String(k)]))
    var copy = m.copy()
    var saved = m.get("1")
    m.borrow_value("1").append("edited")
    m.reserve(256)
    assert_equal(m.borrow_value("1")[1], "edited")
    assert_equal(len(saved.value()), 1)
    assert_equal(len(copy.borrow_value("1")), 1)
    assert_true(m.remove("1"))
    with assert_raises():
        _ = m.borrow_value("1")
    assert_equal(copy.borrow_value("1")[0], "1")


@fieldwise_init
struct _Key(Copyable, Equatable, Hashable, Movable):
    var identity: Int
    var description: String

    def __eq__(self, other: Self) -> Bool:
        return self.identity == other.identity

    def __hash__(self, mut hasher: Some[Hasher]):
        self.identity.__hash__(hasher)


def test_equal_keys_retain_original_representation() raises:
    comptime width = simd_width_of[UInt8]()
    var m = HashMap[_Key, Int, probe_width=width]()
    var s = HashSet[_Key, probe_width=width]()
    for k in range(90):
        assert_true(m.insert(_Key(k, "original"), k))
        assert_true(s.insert(_Key(k, "original")))
    for k in range(90):
        assert_true(not m.insert(_Key(k, "replacement"), k + 1))
        assert_true(not s.insert(_Key(k, "replacement")))
        assert_equal(s.get(_Key(k, "query")).value().description, "original")
    for item in m.entries():
        assert_equal(item.key.description, "original")
        assert_equal(item.value, item.key.identity + 1)
    for k in s.keys():
        assert_equal(k.description, "original")


def test_all_starting_offsets_and_short_tables() raises:
    comptime M = HashMap[Int, Int, _identity, 64]
    var m = M()
    for capacity in [8, 16, 32, 64, 128]:
        m.reserve(capacity // 2)
        assert_equal(m.capacity(), capacity)
        for start in range(capacity):
            m.clear()
            for step in range(capacity // 2):
                var key = start + step * capacity
                assert_true(m.insert(key, step))
            assert_true(m.remove(start))
            assert_true(not m.contains(start))
            for step in range(1, capacity // 2):
                var key = start + step * capacity
                assert_equal(m.get(key).value(), step)
            assert_true(not m.contains(start + capacity * capacity))
            assert_true(m.insert(start, -1))
            assert_equal(m.tombstones(), 0)
            assert_equal(m.get(start).value(), -1)


@fieldwise_init
struct _CountedKey(Copyable, Equatable, Hashable, Movable):
    var rank: Int
    var checks: ArcPointer[Int]

    def __eq__(self, other: Self) -> Bool:
        self.checks[] += 1
        return self.rank == other.rank

    def __hash__(self, mut hasher: Some[Hasher]):
        self.rank.__hash__(hasher)


def _same_home(key: _CountedKey) -> UInt64:
    return UInt64(key.rank) * 256 + 255


def _count_checks[width: Int]() raises -> Int:
    var calls = ArcPointer(0)
    var table = HashMap[_CountedKey, Int, _same_home, width]()
    table.reserve(128)
    for i in range(120):
        assert_true(table.insert(_CountedKey(i, calls), i))
    calls[] = 0
    assert_true(not table.contains(_CountedKey(200, calls)))
    return calls[]


def test_fingerprints_skip_full_key_comparisons() raises:
    comptime M = HashMap[_CountedKey, Int, _same_home, 16]
    assert_equal(_count_checks[1](), 120)
    comptime if M._grouped:
        # The 120 occupied slots share their starting index. Only the
        # few with a matching fingerprint can reach the equality callback.
        assert_true(_count_checks[16]() < 10)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
