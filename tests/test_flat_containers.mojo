from std.testing import (
    assert_equal,
    assert_false,
    assert_true,
    assert_raises,
    TestSuite,
)
from datastructures import FlatMap, FlatSet


@fieldwise_init
struct Record(Comparable, Copyable, Movable):
    var rank: Int
    var payload: String

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.payload == other.payload


def test_empty_singleton_and_limits() raises:
    var keys = FlatSet[Int]()
    var mapping = FlatMap[Int, String]()
    assert_equal(len(keys), 0)
    assert_equal(len(mapping), 0)
    assert_equal(len(keys.to_list()), 0)
    assert_equal(len(mapping.entries()), 0)
    assert_false(0 in keys)
    assert_false(0 in mapping)
    assert_false(keys.lower_bound(0))
    assert_false(keys.upper_bound(0))
    assert_false(mapping.lower_bound(0))
    assert_false(mapping.upper_bound(0))
    assert_false(mapping.get(0))
    assert_false(keys.remove(0))
    assert_false(mapping.remove(0))
    with assert_raises():
        _ = mapping[0]
    keys.clear()
    mapping.clear()
    for key in [0, Int.min, Int.max]:
        assert_true(keys.insert(key))
        assert_true(mapping.insert_or_assign(key, String(key)))
        assert_false(keys.insert(key))
        assert_false(mapping.insert_or_assign(key, "replacement"))
        assert_equal(mapping[key], "replacement")
        assert_true(key in keys)
        assert_equal(keys.lower_bound(key).value(), key)
    assert_equal(keys.to_list(), [Int.min, 0, Int.max])
    assert_equal(keys.upper_bound(Int.min).value(), 0)
    assert_equal(mapping.upper_bound(0).value().key, Int.max)
    assert_false(keys.upper_bound(Int.max))
    assert_false(mapping.upper_bound(Int.max))
    for key in [0, Int.max, Int.min]:
        assert_true(keys.remove(key))
        assert_true(mapping.remove(key))
        assert_false(keys.remove(key))
        assert_false(mapping.remove(key))
    assert_equal(len(keys), 0)
    assert_equal(len(mapping), 0)


def audit(
    keys: FlatSet[Int],
    mapping: FlatMap[Int, Int],
    present: List[Bool],
    values: List[Int],
) raises:
    # Dense direct-address oracle: no binary search or sorted mutation.
    var snapshot = keys.to_list()
    var entries = mapping.entries()
    var count = 0
    for key in range(len(present)):
        if present[key]:
            assert_true(count < len(snapshot))
            assert_true(count < len(entries))
            assert_equal(snapshot[count], key)
            assert_equal(entries[count].key, key)
            assert_equal(entries[count].value, values[key])
            count += 1
    assert_equal(len(keys), count)
    assert_equal(len(mapping), count)
    assert_equal(len(snapshot), count)
    assert_equal(len(entries), count)
    if count:
        assert_equal(keys.minimum(), snapshot[0])
        assert_equal(keys.maximum(), snapshot[count - 1])
        assert_equal(mapping.minimum().key, snapshot[0])
        assert_equal(mapping.maximum().key, snapshot[count - 1])
    else:
        with assert_raises():
            _ = keys.minimum()
        with assert_raises():
            _ = keys.maximum()
        with assert_raises():
            _ = mapping.minimum()
        with assert_raises():
            _ = mapping.maximum()
    for query in range(-1, len(present) + 1):
        var exists = query >= 0 and query < len(present) and present[query]
        assert_equal(query in keys, exists)
        assert_equal(query in mapping, exists)
        var found = mapping.get(query)
        assert_equal(Bool(found), exists)
        if exists:
            assert_equal(found.value(), values[query])
            assert_equal(mapping[query], values[query])
        var lo = -1
        var hi = -1
        for candidate in range(len(present)):
            if present[candidate]:
                if lo == -1 and candidate >= query:
                    lo = candidate
                if hi == -1 and candidate > query:
                    hi = candidate
        var before = -1
        for candidate in range(min(query, len(present))):
            if present[candidate]:
                before = candidate
        assert_equal(keys.search(query), exists)
        assert_equal(Bool(keys.predecessor(query)), before != -1)
        if before != -1:
            assert_equal(keys.predecessor(query).value(), before)
        assert_equal(Bool(keys.successor(query)), hi != -1)
        if hi != -1:
            assert_equal(keys.successor(query).value(), hi)
        assert_equal(Bool(mapping.search(query)), exists)
        assert_equal(Bool(mapping.predecessor(query)), before != -1)
        if before != -1:
            assert_equal(mapping.predecessor(query).value().key, before)
            assert_equal(
                mapping.predecessor(query).value().value, values[before]
            )
        assert_equal(Bool(mapping.successor(query)), hi != -1)
        if hi != -1:
            assert_equal(mapping.successor(query).value().key, hi)
        var sl = keys.lower_bound(query)
        var su = keys.upper_bound(query)
        var ml = mapping.lower_bound(query)
        var mu = mapping.upper_bound(query)
        assert_equal(Bool(sl), lo != -1)
        assert_equal(Bool(ml), lo != -1)
        assert_equal(Bool(su), hi != -1)
        assert_equal(Bool(mu), hi != -1)
        if lo != -1:
            assert_equal(sl.value(), lo)
            assert_equal(ml.value().key, lo)
            assert_equal(ml.value().value, values[lo])
        if hi != -1:
            assert_equal(su.value(), hi)
            assert_equal(mu.value().key, hi)
            assert_equal(mu.value().value, values[hi])


def test_exhaustive_short_sequences() raises:
    # All 6^5 insert/remove sequences on three keys, audited at every prefix.
    for sequence in range(7776):
        var keys = FlatSet[Int]()
        var mapping = FlatMap[Int, Int]()
        var present = List[Bool](length=3, fill=False)
        var values = List[Int](length=3, fill=0)
        var code = sequence
        for step in range(5):
            var op = code % 6
            code //= 6
            var key = op // 2
            if op % 2 == 0:
                assert_equal(keys.insert(key), not present[key])
                assert_equal(
                    mapping.insert_or_assign(key, step), not present[key]
                )
                present[key] = True
                values[key] = step
            else:
                assert_equal(keys.delete(key), present[key])
                assert_equal(mapping.delete(key), present[key])
                present[key] = False
            audit(keys, mapping, present, values)


def test_growth_shifts_and_deterministic_model() raises:
    var keys = FlatSet[Int]()
    var mapping = FlatMap[Int, Int]()
    var present = List[Bool](length=65, fill=False)
    var values = List[Int](length=65, fill=0)
    # Descending insertion moves every live element and crosses growth sizes.
    for key in range(64, -1, -1):
        assert_true(keys.insert(key))
        assert_true(mapping.insert_or_assign(key, -key))
        present[key] = True
        values[key] = -key
        audit(keys, mapping, present, values)
    var state = UInt64(20260930)
    for step in range(2500):
        state = state * UInt64(6364136223846793005) + UInt64(
            1442695040888963407
        )
        var key = Int((state >> 32) % 65)
        if step % 233 == 0:
            keys.clear()
            mapping.clear()
            for i in range(65):
                present[i] = False
        elif state % 3 == 0:
            assert_equal(keys.remove(key), present[key])
            assert_equal(mapping.remove(key), present[key])
            present[key] = False
        else:
            assert_equal(keys.insert(key), not present[key])
            assert_equal(mapping.insert_or_assign(key, step), not present[key])
            present[key] = True
            values[key] = step
        audit(keys, mapping, present, values)
        if step % 97 == 0:
            var copied_keys = keys.copy()
            var copied_map = mapping.copy()
            copied_keys.clear()
            copied_map.clear()
            audit(keys, mapping, present, values)


def test_owned_keys_values_equivalence_and_snapshots() raises:
    var keys = FlatSet[Record]()
    var mapping = FlatMap[Record, List[String]]()
    for i in range(70, -1, -1):
        assert_true(keys.insert(Record(i, "original")))
        assert_true(
            mapping.insert_or_assign(Record(i, "original"), [String(i)])
        )
    for i in range(71):
        assert_false(keys.insert(Record(i, "discarded")))
        assert_false(
            mapping.insert_or_assign(Record(i, "discarded"), ["updated"])
        )
    var query = Record(35, "query")
    assert_true(query in keys)
    assert_true(query in mapping)
    assert_equal(keys.lower_bound(query).value().payload, "original")
    assert_equal(mapping.lower_bound(query).value().key.payload, "original")
    var copied_keys = keys.copy()
    var copied_map = mapping.copy()
    var snapshot = keys.to_list()
    var entries = mapping.entries()
    var found = mapping.get(query)
    var lower = mapping.lower_bound(query)
    var upper = mapping.upper_bound(query)
    var direct = mapping[query]
    direct[0] = "detached"
    snapshot[35].payload = "detached"
    entries[35].key.payload = "detached"
    entries[35].value[0] = "detached"
    assert_equal(mapping[query][0], "updated")
    assert_equal(keys.lower_bound(query).value().payload, "original")
    assert_equal(mapping.lower_bound(query).value().key.payload, "original")
    for i in range(71):
        assert_true(keys.remove(Record(i, "erase")))
        assert_true(mapping.remove(Record(i, "erase")))
    keys.clear()
    mapping.clear()
    assert_equal(found.value()[0], "updated")
    assert_equal(lower.value().key.rank, 35)
    assert_equal(upper.value().key.rank, 36)
    assert_equal(copied_map[query][0], "updated")
    assert_equal(len(copied_keys), 71)
    var moved_keys = copied_keys^
    var moved_map = copied_map^
    _ = keys.insert(Record(-1, "destroy on assignment"))
    _ = mapping.insert_or_assign(Record(-1, "old"), ["destroy on assignment"])
    keys = moved_keys^
    mapping = moved_map^
    assert_equal(len(keys), 71)
    assert_equal(mapping[query][0], "updated")
    assert_false(mapping.insert_or_assign(query.copy(), ["changed"]))
    assert_equal(mapping[query][0], "changed")
    var strings = FlatSet[String]()
    assert_true(strings.insert("beta"))
    assert_true(strings.insert("alpha"))
    assert_equal(strings.to_list(), [String("alpha"), "beta"])


def test_borrowed_keys_entries_and_values() raises:
    var keys = FlatSet[String]()
    var mapping = FlatMap[String, List[String]]()
    assert_equal(len(keys.values_view()), 0)
    assert_equal(len(mapping.entries_view()), 0)
    with assert_raises():
        _ = mapping.borrow_value("missing")

    _ = keys.insert("beta")
    _ = keys.insert("alpha")
    _ = mapping.insert_or_assign("beta", ["second"])
    _ = mapping.insert_or_assign("alpha", ["first"])
    var saved = mapping["alpha"]

    # Subscripts of temporary views forward the storage origin.
    ref first_key = keys.values_view()[0]
    ref first_entry = mapping.entries_view()[0]
    assert_equal(first_key, "alpha")
    assert_equal(first_entry.key, "alpha")
    assert_equal(first_entry.value[0], "first")

    ref value = mapping.borrow_value("alpha")
    value.append("edited")
    assert_equal(mapping.entries_view()[0].value[1], "edited")
    assert_equal(len(saved), 1)
    assert_true(keys.remove("alpha"))
    assert_true(mapping.remove("alpha"))
    assert_equal(keys.values_view()[0], "beta")
    assert_equal(mapping.entries_view()[0].key, "beta")


def test_set_insert_range_matches_single_insertions() raises:
    # Few ranks and many payloads, so the surviving representative matters.
    var state = UInt64(77)
    for n in [0, 1, 2, 7, 40]:
        for m in [0, 1, 2, 3, 33, 200]:
            for ranks in [1, 5, 300]:
                var single = FlatSet[Record]()
                for i in range(n):
                    state = state * 6364136223846793005 + 1442695040888963407
                    var rank = Int((state >> 33) % UInt64(ranks))
                    _ = single.insert(Record(rank, "old" + String(i)))
                var bulk = single.copy()
                var rows = List[Record]()
                var added = 0
                for i in range(m):
                    state = state * 6364136223846793005 + 1442695040888963407
                    var rank = Int((state >> 33) % UInt64(ranks))
                    rows.append(Record(rank, "new" + String(i)))
                    added += Int(single.insert(rows[i].copy()))
                assert_equal(bulk.insert_range(rows), added)
                assert_equal(len(rows), m)
                assert_equal(len(bulk), len(single))
                for i in range(len(single)):
                    assert_equal(
                        bulk.values_view()[i].payload,
                        single.values_view()[i].payload,
                    )
                if not n:
                    var built = FlatSet[Record](rows)
                    assert_equal(len(built), len(single))
                    for i in range(len(single)):
                        assert_true(
                            built.values_view()[i] == single.values_view()[i]
                        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
