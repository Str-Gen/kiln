from std.testing import (
    assert_equal,
    assert_false,
    assert_true,
    assert_raises,
    TestSuite,
)
from datastructures import OrderedMap, OrderedMultiSet, RedBlackTree, MapEntry
from datastructures.red_black_tree import _Link


@fieldwise_init
struct Record(Comparable, Copyable, Movable):
    var rank: Int
    var payload: String

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.payload == other.payload


def visit[
    T: Copyable & Deinitable & Comparable
](
    tree: RedBlackTree[T], link: _Link, parent: _Link, depth: Int, limit: Int
) raises -> Tuple[Int, Int]:
    assert_true(depth <= 2 * limit + 1)
    if not link:
        return (1, 0)
    var node = tree._node(link)
    assert_true(node[].parent == parent)
    if node[].red:
        assert_false(tree._red(node[].left))
        assert_false(tree._red(node[].right))
    var left = visit(tree, node[].left, link, depth + 1, limit)
    var right = visit(tree, node[].right, link, depth + 1, limit)
    assert_equal(left[0], right[0])
    return (left[0] + Int(not node[].red), left[1] + right[1] + 1)


def audit[T: Copyable & Deinitable & Comparable](tree: RedBlackTree[T]) raises:
    var limit = 0
    var power = 1
    while power < len(tree) + 1:
        power *= 2
        limit += 1
    assert_false(tree._red(tree._root))
    assert_equal(visit(tree, tree._root, None, 0, limit)[1], len(tree))
    var values = tree.to_list()
    assert_equal(len(values), len(tree))
    for i in range(1, len(values)):
        assert_false(values[i] < values[i - 1])


def test_empty_missing_and_boundaries() raises:
    var mapping = OrderedMap[Int, String]()
    var bag = OrderedMultiSet[Int]()
    assert_equal(len(mapping), 0)
    assert_equal(len(mapping.entries()), 0)
    assert_false(mapping.get(0))
    assert_false(mapping.lower_bound(0))
    assert_false(mapping.upper_bound(0))
    assert_false(0 in mapping)
    assert_false(mapping.remove(0))
    with assert_raises():
        _ = mapping[0]
    assert_equal(len(bag), 0)
    assert_equal(len(bag.values()), 0)
    assert_false(0 in bag)
    assert_false(bag.remove_one(0))
    assert_equal(bag.remove_all(0), 0)
    assert_equal(bag.count(0), 0)
    assert_false(bag.lower_bound(0))
    assert_false(bag.upper_bound(0))
    mapping.clear()
    mapping.clear()
    bag.clear()
    bag.clear()
    _ = mapping.insert_or_assign(0, "zero")
    bag.insert(0)
    assert_equal(mapping.lower_bound(-1).value().key, 0)
    assert_equal(mapping.upper_bound(-1).value().key, 0)
    assert_false(mapping.lower_bound(1))
    assert_false(mapping.upper_bound(0))
    assert_equal(bag.lower_bound(-1).value(), 0)
    assert_equal(bag.upper_bound(-1).value(), 0)
    assert_false(bag.lower_bound(1))
    assert_false(bag.upper_bound(0))
    assert_false(mapping.remove(1))
    assert_false(bag.remove_one(1))
    with assert_raises():
        _ = mapping[1]
    assert_equal(mapping[0], "zero")
    assert_true(mapping.remove(0))
    assert_true(bag.remove_one(0))
    for key in [Int.min, Int.max]:
        assert_true(mapping.insert_or_assign(key, "edge"))
        bag.insert(key)
    assert_equal(mapping.lower_bound(Int.min).value().key, Int.min)
    assert_equal(mapping.upper_bound(Int.min).value().key, Int.max)
    assert_false(mapping.upper_bound(Int.max))
    assert_equal(bag.upper_bound(Int.min).value(), Int.max)
    assert_false(bag.upper_bound(Int.max))


def test_equivalence_replacement_and_owned_snapshots() raises:
    var mapping = OrderedMap[Record, List[String]]()
    assert_true(mapping.insert_or_assign(Record(2, "original"), ["first"]))
    for i in range(100):
        assert_false(
            mapping.insert_or_assign(Record(2, String(i)), [String(i)])
        )
        assert_equal(len(mapping), 1)
        assert_equal(mapping.entries()[0].key.payload, "original")
        assert_equal(mapping[Record(2, "query")][0], String(i))
    assert_true(Record(2, "unequal") in mapping)
    var copied = mapping.copy()
    var snapshot = mapping.entries()
    var found = mapping.get(Record(2, "query"))
    var lower = mapping.lower_bound(Record(2, "query"))
    var direct = mapping[Record(2, "query")]
    direct[0] = "detached"
    snapshot[0].key.payload = "detached"
    snapshot[0].value[0] = "detached"
    assert_equal(mapping.entries()[0].key.payload, "original")
    assert_equal(mapping[Record(2, "query")][0], "99")
    assert_true(mapping.remove(Record(2, "different")))
    mapping.clear()
    assert_equal(found.value()[0], "99")
    assert_equal(lower.value().key.payload, "original")
    assert_equal(copied[Record(2, "query")][0], "99")
    assert_false(copied.insert_or_assign(Record(2, "new key"), ["new value"]))
    assert_equal(copied.entries()[0].key.payload, "original")
    var moved = copied^
    assert_equal(moved[Record(2, "query")][0], "new value")
    var assigned = OrderedMap[Record, List[String]]()
    _ = assigned.insert_or_assign(Record(9, "destroy me"), ["old"])
    assigned = moved^
    assert_equal(len(assigned), 1)
    assert_equal(assigned[Record(2, "query")][0], "new value")


def test_duplicate_payloads_and_copies() raises:
    var bag = OrderedMultiSet[Record]()
    for i in range(256):
        bag.insert(Record(2, String(i)))
        if i % 7 == 0:
            bag.insert(Record(1, "left"))
            bag.insert(Record(3, "right"))
        audit(bag._tree)
    assert_equal(bag.count(Record(2, "query")), 256)
    var copied = bag.copy()
    var snapshot = bag.values()
    snapshot[0].payload = "detached"
    assert_equal(bag.lower_bound(Record(0, "q")).value().payload, "left")
    assert_equal(bag.upper_bound(Record(2, "q")).value().payload, "right")
    var first = bag.lower_bound(Record(2, "q"))
    for i in range(256):
        assert_equal(bag.lower_bound(Record(2, "q")).value().payload, String(i))
        assert_true(bag.remove_one(Record(2, "q")))
        assert_equal(bag.count(Record(2, "q")), 255 - i)
        audit(bag._tree)
    assert_equal(first.value().payload, "0")
    assert_false(bag.remove_one(Record(2, "q")))
    assert_equal(copied.remove_all(Record(2, "q")), 256)
    assert_equal(copied.remove_all(Record(2, "q")), 0)
    assert_equal(len(copied), len(bag))
    bag.clear()
    assert_true(len(copied) > 0)
    var moved = copied^
    var assigned = OrderedMultiSet[Record]()
    assigned.insert(Record(9, "destroy me"))
    assigned = moved^
    assert_equal(assigned.count(Record(1, "q")), 37)
    assigned.clear()
    assigned.insert(Record(5, "reuse"))
    assert_equal(assigned.values()[0].payload, "reuse")


def check_models(
    mapping: OrderedMap[Record, String],
    bag: OrderedMultiSet[Record],
    entries: List[MapEntry[Record, String]],
    values: List[Record],
) raises:
    audit(mapping._tree)
    audit(bag._tree)
    var actual = mapping.entries()
    var occurrences = bag.values()
    assert_equal(len(actual), len(entries))
    assert_equal(len(mapping), len(entries))
    assert_equal(len(occurrences), len(values))
    assert_equal(len(bag), len(values))
    for i in range(len(entries)):
        assert_equal(actual[i].key.rank, entries[i].key.rank)
        assert_equal(actual[i].key.payload, entries[i].key.payload)
        assert_equal(actual[i].value, entries[i].value)
    for i in range(len(values)):
        assert_equal(occurrences[i].rank, values[i].rank)
        assert_equal(occurrences[i].payload, values[i].payload)
    if len(values):
        assert_equal(bag.minimum().payload, values[0].payload)
        assert_equal(bag.maximum().payload, values[len(values) - 1].payload)
    else:
        with assert_raises():
            _ = bag.minimum()
        with assert_raises():
            _ = bag.maximum()
    if len(entries):
        assert_equal(mapping.minimum().key.payload, entries[0].key.payload)
        assert_equal(mapping.maximum().value, entries[len(entries) - 1].value)
    else:
        with assert_raises():
            _ = mapping.minimum()
        with assert_raises():
            _ = mapping.maximum()
    for rank in range(-1, 34):
        var q = Record(rank, "query")
        var lower = 0
        while lower < len(entries) and entries[lower].key.rank < rank:
            lower += 1
        var upper = lower
        while upper < len(entries) and entries[upper].key.rank == rank:
            upper += 1
        assert_equal(q in mapping, lower != upper)
        var found = mapping.get(q)
        assert_equal(Bool(found), lower != upper)
        if found:
            assert_equal(found.value(), entries[lower].value)
        var lo = mapping.lower_bound(q)
        var hi = mapping.upper_bound(q)
        assert_equal(Bool(lo), lower < len(entries))
        assert_equal(Bool(hi), upper < len(entries))
        if lo:
            assert_equal(lo.value().key.payload, entries[lower].key.payload)
            assert_equal(lo.value().value, entries[lower].value)
        if hi:
            assert_equal(hi.value().key.payload, entries[upper].key.payload)
            assert_equal(hi.value().value, entries[upper].value)
        var searched = mapping.search(q)
        assert_equal(Bool(searched), lower != upper)
        if searched:
            assert_equal(searched.value(), entries[lower].value)
        var after = mapping.successor(q)
        var before = mapping.predecessor(q)
        assert_equal(Bool(after), upper < len(entries))
        assert_equal(Bool(before), lower > 0)
        if after:
            assert_equal(after.value().key.payload, entries[upper].key.payload)
        if before:
            assert_equal(
                before.value().key.payload, entries[lower - 1].key.payload
            )
            assert_equal(before.value().value, entries[lower - 1].value)
        lower = 0
        while lower < len(values) and values[lower].rank < rank:
            lower += 1
        upper = lower
        while upper < len(values) and values[upper].rank == rank:
            upper += 1
        assert_equal(bag.count(q), upper - lower)
        assert_equal(q in bag, lower != upper)
        assert_equal(bag.search(q), lower != upper)
        var next = bag.successor(q)
        var previous = bag.predecessor(q)
        assert_equal(Bool(next), upper < len(values))
        assert_equal(Bool(previous), lower > 0)
        if next:
            assert_equal(next.value().payload, values[upper].payload)
        if previous:
            assert_equal(previous.value().payload, values[lower - 1].payload)
        var blo = bag.lower_bound(q)
        var bhi = bag.upper_bound(q)
        assert_equal(Bool(blo), lower < len(values))
        assert_equal(Bool(bhi), upper < len(values))
        if blo:
            assert_equal(blo.value().payload, values[lower].payload)
        if bhi:
            assert_equal(bhi.value().payload, values[upper].payload)


def test_deterministic_independent_models() raises:
    # Stable sorted lists, with linear scans/shifts, independent of tree logic.
    var mapping = OrderedMap[Record, String]()
    var bag = OrderedMultiSet[Record]()
    var entries = List[MapEntry[Record, String]]()
    var values = List[Record]()
    var state = UInt64(20260930)
    for step in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var rank = Int((state >> 32) % 33)
        var op = Int((state >> 16) % 6)
        var q = Record(rank, String(step))
        var index = 0
        while index < len(entries) and entries[index].key.rank < rank:
            index += 1
        var present = index < len(entries) and entries[index].key.rank == rank
        if op < 3:
            assert_equal(
                mapping.insert_or_assign(q.copy(), String(step)), not present
            )
            if present:
                entries[index].value = String(step)
            else:
                entries.insert(
                    index, MapEntry[Record, String](q.copy(), String(step))
                )
        elif op < 5:
            if step % 2:
                assert_equal(mapping.remove(q), present)
            else:
                assert_equal(mapping.delete(q), present)
            if present:
                _ = entries.pop(index)
        index = 0
        while index < len(values) and values[index].rank < rank:
            index += 1
        var end = index
        while end < len(values) and values[end].rank == rank:
            end += 1
        if op < 3:
            bag.insert(q.copy())
            values.insert(end, q.copy())
        elif op == 3:
            if step % 2:
                assert_equal(bag.remove_one(q), end > index)
            else:
                assert_equal(bag.delete(q), end > index)
            if end > index:
                _ = values.pop(index)
        elif op == 4:
            assert_equal(bag.remove_all(q), end - index)
            for _ in range(end - index):
                _ = values.pop(index)
        check_models(mapping, bag, entries, values)
        if step % 97 == 0:
            var mc = mapping.copy()
            var bc = bag.copy()
            check_models(mc, bc, entries, values)
            mc.clear()
            bc.clear()


def test_deletion_shapes_and_monotone_inputs() raises:
    var orders: List[List[Int]] = [
        [40, 20, 70, 10, 30, 50, 80, 45, 60, 47],
        [3, 2, 1],
        [1, 2, 3],
        [3, 1, 2],
        [1, 3, 2],
    ]
    for order in orders:
        var mapping = OrderedMap[Int, String]()
        var bag = OrderedMultiSet[Int]()
        for key in order:
            _ = mapping.insert_or_assign(key, String(key))
            bag.insert(key)
            audit(mapping._tree)
            audit(bag._tree)
        for key in order:
            assert_equal(mapping[key], String(key))
            assert_true(mapping.remove(key))
            assert_true(bag.remove_one(key))
            audit(mapping._tree)
            audit(bag._tree)
    for reverse in range(2):
        var mapping = OrderedMap[Int, String]()
        var bag = OrderedMultiSet[Int]()
        for i in range(2048):
            var key = i
            if reverse:
                key = 2047 - i
            _ = mapping.insert_or_assign(key, String(key))
            bag.insert(key)
            bag.insert(key)
        audit(mapping._tree)
        audit(bag._tree)
        for i in range(2048):
            var key = i // 2
            if i % 2:
                key = 2047 - i // 2
            assert_equal(mapping[key], String(key))
            assert_true(mapping.remove(key))
            assert_equal(bag.remove_all(key), 2)
            if i % 31 == 0:
                audit(mapping._tree)
                audit(bag._tree)
        assert_equal(len(mapping), 0)
        assert_equal(len(bag), 0)


@fieldwise_init
struct Descending(Comparable, Copyable, Movable):
    var number: Int

    def __lt__(self, other: Self) -> Bool:
        return self.number > other.number

    def __eq__(self, other: Self) -> Bool:
        return self.number == other.number


def test_custom_order_and_optional_values() raises:
    var mapping = OrderedMap[Descending, Optional[String]]()
    var bag = OrderedMultiSet[Descending]()
    var empty_map = mapping.copy()
    var empty_bag = bag.copy()
    assert_equal(len(empty_map), 0)
    assert_equal(len(empty_bag), 0)
    for i in range(5):
        assert_true(mapping.insert_or_assign(Descending(i), Optional[String]()))
        bag.insert(Descending(i))
        bag.insert(Descending(i))
    var found = mapping.get(Descending(2))
    assert_true(found)
    assert_false(found.value())
    assert_false(mapping.get(Descending(9)))
    assert_false(
        mapping.insert_or_assign(Descending(2), Optional[String]("two"))
    )
    assert_equal(mapping[Descending(2)].value(), "two")
    assert_equal(mapping.lower_bound(Descending(2)).value().key.number, 2)
    assert_equal(mapping.upper_bound(Descending(2)).value().key.number, 1)
    assert_equal(bag.lower_bound(Descending(2)).value().number, 2)
    assert_equal(bag.upper_bound(Descending(2)).value().number, 1)
    var entries = mapping.entries()
    var values = bag.values()
    for i in range(5):
        assert_equal(entries[i].key.number, 4 - i)
        assert_equal(values[2 * i].number, 4 - i)
        assert_equal(values[2 * i + 1].number, 4 - i)
    assert_false(mapping.lower_bound(Descending(-1)))
    assert_false(mapping.upper_bound(Descending(0)))
    assert_false(bag.lower_bound(Descending(-1)))
    assert_false(bag.upper_bound(Descending(0)))
    audit(mapping._tree)
    audit(bag._tree)


def test_long_runs_against_model() raises:
    # Runs straddle the cutoff between single removals and one cut.
    for size in range(1, 41):
        var bag = OrderedMultiSet[Record]()
        for i in range(5 * size):
            bag.insert(Record(i % 5, String(i)))
        for i in range(size // 2):
            assert_true(bag.remove_one(Record(2, "")))
            assert_equal(bag.count(Record(2, "")), size - i - 1)
        var other = bag.copy()
        for rank in [2, 0, 4, 1, 3, 3]:
            var expected = bag.count(Record(rank, ""))
            var before = len(bag)
            assert_equal(bag.remove_all(Record(rank, "")), expected)
            assert_equal(len(bag), before - expected)
            assert_equal(bag.count(Record(rank, "")), 0)
            audit(bag._tree)
            bag.insert(Record(rank, "again"))
            assert_equal(bag.count(Record(rank, "")), 1)
            assert_true(bag.remove_one(Record(rank, "")))
        assert_equal(len(bag), 0)
        assert_equal(len(other), 5 * size - size // 2)
        assert_equal(other.values()[size].payload, "1")
        audit(other._tree)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
