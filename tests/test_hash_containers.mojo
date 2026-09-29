"""Scalar hash contracts against a native linear model and adversarial hashes."""
from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from std.hashlib import Hasher
from std.memory import ArcPointer
from datastructures import HashMap, HashSet, HashEntry


def constant_hash(key: Int) -> UInt64:
    return 7


def identity_hash(key: Int) -> UInt64:
    return UInt64(key)


def normal_hash(key: Int) -> UInt64:
    return hash(key)


def find(model: List[HashEntry[Int, Int]], key: Int) -> Int:
    for i in range(len(model)):
        if model[i].key == key:
            return i
    return -1


def audit[
    K: Copyable & Deinitable & Hashable & Equatable,
    V: Copyable & Deinitable,
    h: def(K) thin -> UInt64,
](table: HashMap[K, V, h]) raises:
    var cap = table.capacity()
    assert_true(cap == 0 or (cap >= 8 and (cap & (cap - 1)) == 0))
    var live = 0
    var occupied = 0
    for i in range(cap):
        if table._slots[i].used:
            occupied += 1
        if table._slots[i].entry:
            live += 1
            assert_true(table._slots[i].used)
            # Each key's probe chain must reach its actual slot without an empty.
            var index = Int(
                h(table._slots[i].entry.value().key) & UInt64(cap - 1)
            )
            var steps = 0
            while index != i:
                assert_true(table._slots[index].used)
                index = (index + 1) & (cap - 1)
                steps += 1
                assert_true(steps < cap)
            var found, located = table._probe(table._slots[i].entry.value().key)
            assert_true(found)
            assert_equal(located, i)  # Also rules out equal duplicate entries.
    assert_equal(live, len(table))
    assert_equal(occupied, live + table.tombstones())
    assert_true(live <= cap // 2)
    assert_true(occupied <= cap - cap // 4)


def check[
    h: def(Int) thin -> UInt64
](
    table: HashMap[Int, Int, h],
    unique: HashSet[Int, h],
    model: List[HashEntry[Int, Int]],
) raises:
    audit(table)
    audit(unique._map)
    assert_equal(len(table), len(model))
    assert_equal(len(unique), len(model))
    var entries = table.entries()
    var keys = table.keys()
    var set_keys = unique.keys()
    assert_equal(len(entries), len(model))
    assert_equal(len(keys), len(model))
    assert_equal(len(set_keys), len(model))
    for i in range(len(model)):
        var key = model[i].key
        assert_true(key in table)
        assert_true(key in unique)
        assert_equal(table.get(key).value(), model[i].value)
        assert_equal(unique.get(key).value(), key)
        var matches = 0
        var key_matches = 0
        var set_matches = 0
        for entry in entries:
            if entry.key == key:
                matches += 1
                assert_equal(entry.value, model[i].value)
        for k in keys:
            key_matches += Int(k == key)
        for k in set_keys:
            set_matches += Int(k == key)
        assert_equal(matches, 1)
        assert_equal(key_matches, 1)
        assert_equal(set_matches, 1)
    for missing in [-999, 999]:
        assert_false(table.contains(missing))
        assert_false(table.get(missing))
        assert_false(unique.contains(missing))
        assert_false(unique.get(missing))


def model_sequence[h: def(Int) thin -> UInt64](seed: UInt64) raises:
    var table = HashMap[Int, Int, h]()
    var unique = HashSet[Int, h]()
    var model = List[HashEntry[Int, Int]]()
    var state = seed
    for step in range(2500):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int((state >> 32) % 97) - 48
        var op = Int((state >> 16) % 10)
        var at = find(model, key)
        if op < 4:
            assert_equal(table.insert(key, step), at < 0)
            assert_equal(unique.insert(key), at < 0)
            if at < 0:
                model.append(HashEntry[Int, Int](key, step))
            else:
                model[at].value = step
        elif op < 6:
            assert_equal(table.remove(key), at >= 0)
            assert_equal(unique.remove(key), at >= 0)
            if at >= 0:
                _ = model.pop(at)
        elif op == 6:
            assert_equal(table.contains(key), at >= 0)
            assert_equal(unique.contains(key), at >= 0)
            assert_equal(Bool(table.get(key)), at >= 0)
        elif op == 7:
            var copied = table.copy()
            var set_copy = unique.copy()
            check(copied, set_copy, model)
            _ = copied.insert(999, -1)
            _ = set_copy.insert(999)
            copied.clear()
            set_copy.clear()
        elif op == 8:
            table.reserve(Int(state % 200))
            unique.reserve(Int(state % 200))
        elif step % 29 == 0:
            table.clear()
            unique.clear()
            model.clear()
        check(table, unique, model)


def test_linear_models() raises:
    for seed in [UInt64(1), UInt64(20260930), UInt64(987654321)]:
        model_sequence[normal_hash](seed)
        model_sequence[constant_hash](seed)
        model_sequence[identity_hash](seed)


def test_empty_errors_and_limits() raises:
    var table = HashMap[Int, Int]()
    var unique = HashSet[Int]()
    assert_equal(len(table), 0)
    assert_equal(table.capacity(), 0)
    assert_equal(unique.capacity(), 0)
    assert_equal(len(table.entries()), 0)
    assert_equal(len(unique.keys()), 0)
    assert_false(table.remove(1))
    assert_false(unique.remove(1))
    assert_false(table.get(0))
    assert_false(unique.get(0))
    table.clear()
    unique.clear()
    table.reserve(0)
    unique.reserve(0)
    assert_equal(table.capacity(), 0)
    with assert_raises():
        table.reserve(-1)
    with assert_raises():
        unique.reserve(-1)
    _ = table.insert(1, 2)
    var cap = table.capacity()
    with assert_raises():
        table.reserve(9223372036854775807)
    assert_equal(table.capacity(), cap)
    assert_equal(table.get(1).value(), 2)
    with assert_raises():
        unique.reserve(9223372036854775807)
    for key in [-9223372036854775807 - 1, 9223372036854775807, 0, -1]:
        assert_true(table.insert(key, key))
        assert_true(unique.insert(key))
        assert_equal(table.get(key).value(), key)
    audit(table)
    audit(unique._map)
    # A present empty Optional value must not become a missing map entry.
    var optionals = HashMap[Int, Optional[Int]]()
    _ = optionals.insert(1, Optional[Int]())
    assert_true(optionals.get(1))
    assert_false(optionals.get(1).value())
    assert_false(optionals.get(2))
    _ = optionals.insert(1, Optional[Int](42))
    assert_equal(optionals.get(1).value().value(), 42)


def test_clusters_growth_and_reinsertion() raises:
    var table = HashMap[Int, Int, constant_hash]()
    var unique = HashSet[Int, constant_hash]()
    for key in range(512):
        assert_true(table.insert(key, key * 3))
        assert_true(unique.insert(key))
    # Hash 7 produces a wrapping cluster at the initial capacity of eight.
    audit(table)
    for _ in range(4):
        for key in range(0, 512, 2):
            assert_true(table.remove(key))
            assert_true(unique.remove(key))
            assert_false(table.remove(key))
        for key in range(1, 512, 2):
            assert_equal(table.get(key).value(), key * 3)
            assert_true(unique.contains(key))
            assert_false(table.insert(key, key * 3))
            assert_false(unique.insert(key))
        audit(table)
        for key in range(0, 512, 2):
            assert_true(table.insert(key, key * 3))
            assert_true(unique.insert(key))
        assert_equal(len(table), 512)
        audit(table)
    table.reserve(2048)
    audit(table)
    assert_equal(table.tombstones(), 0)
    for key in range(512):
        assert_equal(table.get(key).value(), key * 3)
    # Explicit small wraparound: slots 7,0,1,2; deletion cannot break the chain.
    var wrap = HashMap[Int, Int, constant_hash]()
    for key in range(4):
        _ = wrap.insert(key, key)
    assert_true(wrap._slots[7].entry)
    assert_true(wrap._slots[0].entry)
    _ = wrap.remove(0)
    assert_false(wrap.insert(3, 99))
    assert_equal(len(wrap), 3)
    assert_true(wrap.insert(4, 4))
    assert_equal(wrap._slots[7].entry.value().key, 4)
    audit(wrap)


def test_tombstone_saturation() raises:
    var table = HashMap[Int, Int, identity_hash]()
    table.reserve(16)
    assert_equal(table.capacity(), 32)
    for key in range(16):
        _ = table.insert(key, key)
    for key in range(16):
        _ = table.remove(key)
    for key in range(16, 24):
        _ = table.insert(key, key)
        _ = table.remove(key)
    assert_equal(len(table), 0)
    assert_equal(table.tombstones(), 24)
    assert_false(table.get(0))
    assert_false(table.get(31))
    var copy = table.copy()
    assert_equal(copy.tombstones(), 24)
    _ = table.insert(24, 24)
    assert_equal(table.capacity(), 32)
    assert_equal(table.tombstones(), 0)
    assert_equal(copy.tombstones(), 24)
    table.clear()
    assert_equal(table.capacity(), 32)
    assert_equal(table.tombstones(), 0)
    audit(table)
    audit(copy)


@fieldwise_init
struct OwnedKey(Copyable, Equatable, Hashable, Movable):
    var id: Int
    var name: String

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __hash__(self, mut hasher: Some[Hasher]):
        self.id.__hash__(hasher)


def owned_label(id: Int) -> String:
    return "independently allocated long owned key or value payload: " + String(
        id
    )


def test_owned_keys_values_and_copies() raises:
    var table = HashMap[OwnedKey, List[String]]()
    var unique = HashSet[OwnedKey]()
    for id in range(128):
        var values: List[String] = [owned_label(id), "second"]
        _ = table.insert(OwnedKey(id, owned_label(id)), values^)
        _ = unique.insert(OwnedKey(id, owned_label(id)))
    for id in range(128):
        var values: List[String] = ["replacement " + String(id)]
        assert_false(table.insert(OwnedKey(id, "discard this key"), values^))
        assert_false(unique.insert(OwnedKey(id, "discard this key")))
        assert_equal(
            unique.get(OwnedKey(id, "query")).value().name, owned_label(id)
        )
    table.reserve(1024)
    unique.reserve(1024)
    var entries = table.entries()
    var keys = unique.keys()
    var copied = table.copy()
    var set_copy = unique.copy()
    for entry in entries:
        assert_equal(entry.key.name, owned_label(entry.key.id))
        assert_equal(entry.value[0], "replacement " + String(entry.key.id))
    var found = table.get(OwnedKey(0, "query"))
    found.value()[0] = "mutated returned value"
    assert_equal(table.get(OwnedKey(0, "query")).value()[0], "replacement 0")
    entries[0].key.name = "mutated snapshot key"
    entries[0].value[0] = "mutated snapshot value"
    keys[0].name = "mutated snapshot key"
    _ = copied.remove(OwnedKey(0, "query"))
    _ = set_copy.remove(OwnedKey(0, "query"))
    assert_true(table.contains(OwnedKey(0, "query")))
    assert_true(unique.contains(OwnedKey(0, "query")))
    var destination = HashMap[OwnedKey, List[String]]()
    var old: List[String] = ["destroy old destination"]
    _ = destination.insert(OwnedKey(-1, "old"), old^)
    destination = table^
    table = destination^
    table.clear()
    unique.clear()
    assert_equal(copied.get(OwnedKey(1, "query")).value()[0], "replacement 1")
    assert_equal(
        set_copy.get(OwnedKey(1, "query")).value().name, owned_label(1)
    )
    assert_equal(len(entries), 128)
    assert_equal(len(keys), 128)
    audit(copied)
    audit(set_copy._map)
    # Default string hashing is a separate generic specialization.
    var strings = HashMap[String, String]()
    assert_true(strings.insert("", "empty key"))
    assert_true(strings.insert(owned_label(1), owned_label(2)))
    assert_false(strings.insert("", "replacement"))
    assert_equal(strings.get("").value(), "replacement")
    var string_set = HashSet[String]()
    assert_true(string_set.insert(""))
    assert_false(string_set.insert(""))
    assert_true(string_set.remove(""))


@fieldwise_init
struct Counts(Movable):
    var made: Int
    var copied: Int
    var destroyed: Int


struct Tracked(Copyable, Equatable, Hashable, Movable):
    var id: Int
    var payload: String
    var counts: ArcPointer[Counts]

    def __init__(out self, id: Int, counts: ArcPointer[Counts]):
        self.id = id
        self.payload = owned_label(id)
        self.counts = counts.copy()
        self.counts[].made += 1

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.payload = copy.payload.copy()
        self.counts = copy.counts.copy()
        self.counts[].copied += 1
        self.counts[].made += 1

    def __deinit__(deinit self):
        self.counts[].destroyed += 1

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __hash__(self, mut hasher: Some[Hasher]):
        self.id.__hash__(hasher)


def tracked_hash(key: Tracked) -> UInt64:
    return UInt64(key.id)


def exercise_lifecycle(counts: ArcPointer[Counts]) raises:
    var table = HashMap[Tracked, Tracked, tracked_hash]()
    table.reserve(16)
    for id in range(16):
        _ = table.insert(Tracked(id, counts), Tracked(id + 100, counts))
    assert_equal(counts[].made - counts[].destroyed, 32)
    var copies = counts[].copied
    table.reserve(32)
    assert_equal(
        counts[].copied, copies
    )  # Growth MOVES, never copies payloads.
    assert_equal(counts[].made - counts[].destroyed, 32)
    var before = counts[].destroyed
    assert_false(table.insert(Tracked(0, counts), Tracked(999, counts)))
    assert_equal(counts[].destroyed - before, 2)  # Incoming key and old value.
    # Make a retained tombstone and check immediate destruction.
    var query = Tracked(1, counts)
    before = counts[].destroyed
    assert_true(table.remove(query))
    assert_equal(counts[].destroyed - before, 2)
    # Occupied saturation with surviving entries forces a same-capacity rebuild.
    for id in range(16, 48):
        _ = table.insert(Tracked(id, counts), Tracked(id + 100, counts))
        var q = Tracked(id, counts)
        _ = table.remove(q)
    assert_equal(table.tombstones(), 33)
    copies = counts[].copied
    _ = table.insert(Tracked(48, counts), Tracked(148, counts))
    assert_equal(table.capacity(), 64)
    assert_equal(table.tombstones(), 0)
    assert_equal(counts[].copied, copies)
    assert_equal(counts[].made - counts[].destroyed, 2 * len(table) + 1)
    var duplicate = table.copy()
    var snapshot = table.entries()
    assert_equal(counts[].copied - copies, 4 * len(table))
    var original_size = len(table)
    before = counts[].destroyed
    table.clear()
    assert_equal(counts[].destroyed - before, 2 * original_size)
    assert_equal(len(duplicate), original_size)
    assert_equal(len(snapshot), original_size)
    # Last-use lifetimes may destroy locals early; touch all owners until here.
    assert_equal(query.id, 1)


def test_exact_owned_lifecycles() raises:
    var counts = ArcPointer[Counts](Counts(0, 0, 0))
    exercise_lifecycle(counts)
    assert_equal(counts[].made, counts[].destroyed)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
