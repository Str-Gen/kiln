"""Closed-interval linear model, red-black/augmentation and ownership checks."""
from std.memory import ArcPointer
from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from std.sys import size_of
from datastructures import IntervalOverlapTree, IntervalRecord
from datastructures.interval_overlap_tree import _Link
from test_order_statistic_tree import audit as audit_ids, permutations


def visit[
    T: Copyable & Deinitable & Comparable
](
    tree: IntervalOverlapTree[T],
    link: _Link,
    parent: _Link,
    depth: Int,
    limit: Int,
    mut records: List[IntervalRecord[T]],
) raises -> Tuple[Int, Int, Optional[T]]:
    assert_true(depth <= 2 * limit + 1)
    if not link:
        return (1, 0, Optional[T]())
    var node = tree._node(link)
    assert_true(node[].parent == parent)
    if node[].red:
        assert_false(tree._red(node[].left))
        assert_false(tree._red(node[].right))
    var left = visit(tree, node[].left, link, depth + 1, limit, records)
    records.append(node[].key.copy())
    var right = visit(tree, node[].right, link, depth + 1, limit, records)
    assert_equal(left[0], right[0])
    # Recompute from actual records, never from cached descendant maxima.
    var maximum = node[].key.high.copy()
    if left[2] and maximum < left[2].value():
        maximum = left[2].value().copy()
    if right[2] and maximum < right[2].value():
        maximum = right[2].value().copy()
    assert_false(maximum < node[].max_high)
    assert_false(node[].max_high < maximum)
    return (
        left[0] + Int(not node[].red),
        1 + max(left[1], right[1]),
        Optional[T](maximum^),
    )


def audit[
    T: Copyable & Deinitable & Comparable
](tree: IntervalOverlapTree[T]) raises:
    var limit = 0
    var power = 1
    while power < len(tree) + 1:
        power *= 2
        limit += 1
    var records = List[IntervalRecord[T]]()
    assert_false(tree._red(tree._root))
    var summary = visit(tree, tree._root, None, 0, limit, records)
    assert_true(summary[1] <= 2 * limit)
    assert_equal(len(records), len(tree))
    for i in range(len(records)):
        assert_false(records[i].high < records[i].low)
        assert_true(records[i].id >= 0 and records[i].id < tree._next_id)
        if i:
            assert_true(records[i - 1] < records[i])
    audit_ids(tree._ids)
    var ids = tree._ids.to_list()
    assert_equal(len(ids), len(records))
    for entry in ids:
        var found = 0
        for record in records:
            if record.id == entry.id:
                found += 1
                assert_true(Bool(entry.low))
                assert_false(record.low < entry.low.value())
                assert_false(entry.low.value() < record.low)
        assert_equal(found, 1)


def check_query(
    tree: IntervalOverlapTree[Int],
    records: List[IntervalRecord[Int]],
    low: Int,
    high: Int,
) raises:
    var expected = 0
    for record in records:
        if record.low <= high and low <= record.high:
            expected += 1
    var witness = tree.search_overlap(low, high)
    assert_equal(Bool(tree.find_any_overlap(low, high)), Bool(witness))
    assert_equal(Bool(witness), expected > 0)
    if witness:
        var found = False
        for record in records:
            if record.id == witness.value().id:
                assert_equal(record.low, witness.value().low)
                assert_equal(record.high, witness.value().high)
                found = record.low <= high and low <= record.high
        assert_true(found)
    var actual = tree.all_overlaps(low, high)
    assert_equal(len(actual), expected)
    for i in range(len(actual)):
        if i:
            assert_true(actual[i - 1] < actual[i])
        var found = False
        for record in records:
            if record == actual[i]:
                found = record.low <= high and low <= record.high
        assert_true(found)


def test_boundaries_and_invalid() raises:
    var tree = IntervalOverlapTree[Int]()
    var model = List[IntervalRecord[Int]]()
    check_query(tree, model, 0, 0)
    assert_false(tree.remove(-1))
    assert_false(tree.remove(0))
    with assert_raises():
        _ = tree.insert(2, 1)
    with assert_raises():
        _ = tree.find_any_overlap(2, 1)
    with assert_raises():
        _ = tree.all_overlaps(2, 1)
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    comptime MIN_INT = -MAX_INT - 1
    var lows: List[Int] = [MIN_INT, MAX_INT, -10, -5, 0, 0, 0, 10, 20]
    var highs: List[Int] = [MIN_INT, MAX_INT, 10, 5, 0, 0, 10, 20, 30]
    for i in range(len(lows)):
        var id = tree.insert(lows[i], highs[i])
        assert_equal(id, i)
        model.append(IntervalRecord[Int](id, lows[i], highs[i]))
        audit(tree)
    for low in [MIN_INT, -11, -10, -5, -1, 0, 5, 10, 11, 20, 30, 31, MAX_INT]:
        check_query(tree, model, low, low)
    check_query(tree, model, MIN_INT, MAX_INT)
    with assert_raises():
        _ = tree.insert(MAX_INT, MIN_INT)
    assert_equal(tree._next_id, len(model))
    # Delete duplicates independently, including point intervals.
    assert_true(tree.remove(4))
    _ = model.pop(4)
    audit(tree)
    check_query(tree, model, 0, 0)
    assert_false(tree.remove(4))
    assert_false(tree.remove(MAX_INT))
    tree.clear()
    model.clear()
    audit(tree)
    check_query(tree, model, MIN_INT, MAX_INT)
    assert_equal(tree.insert(0, 1), 9)
    assert_false(tree.remove(0))
    # Exercise representational exhaustion without allocating enormous storage.
    tree._next_id = MAX_INT - 1
    assert_equal(tree.insert(1, 2), MAX_INT - 1)
    with assert_raises():
        _ = tree.insert(2, 3)
    audit(tree)
    tree.clear()
    with assert_raises():
        _ = tree.insert(2, 3)
    audit(tree)


def test_mixed_linear_model() raises:
    for seed in [UInt64(1), UInt64(42), UInt64(20260930)]:
        var tree = IntervalOverlapTree[Int]()
        var model = List[IntervalRecord[Int]]()
        var stale = List[Int]()
        var state = seed
        for step in range(2500):
            state = state * 6364136223846793005 + 1442695040888963407
            var low = Int((state >> 32) % 81) - 40
            var high = low + Int((state >> 24) % 31)
            var op = Int((state >> 16) % 5)
            if op < 2 or len(model) == 0:
                var id = tree.insert(low, high)
                model.append(IntervalRecord[Int](id, low, high))
            elif op < 4:
                var index = Int(state % UInt64(len(model)))
                var id = model[index].id
                assert_true(tree.delete(id))
                stale.append(id)
                _ = model.pop(index)
                assert_false(tree.remove(id))
            if step % 149 == 0:
                var copied = tree.copy()
                tree.clear()
                audit(tree)
                check_query(copied, model, low, high)
                tree = copied^
                audit(tree)
            if step % 401 == 0:
                tree.clear()
                model.clear()
            audit(tree)
            assert_equal(len(tree), len(model))
            check_query(tree, model, low, high)
            check_query(tree, model, low, low)
            check_query(tree, model, -50, 80)
            if len(stale):
                assert_false(tree.remove(stale[0]))


def test_rotations_and_maximum_deletion() raises:
    for order in [[3, 2, 1], [1, 2, 3], [3, 1, 2], [1, 3, 2]]:
        var tree = IntervalOverlapTree[Int]()
        var model = List[IntervalRecord[Int]]()
        for low in order:
            var id = tree.insert(low, 100 - low)
            model.append(IntervalRecord[Int](id, low, 100 - low))
            audit(tree)
        for record in model:
            assert_true(tree.remove(record.id))
            audit(tree)
    for mode in range(3):
        var tree = IntervalOverlapTree[Int]()
        var model = List[IntervalRecord[Int]]()
        for i in range(160):
            var low = i if mode == 0 else -i
            if mode == 2:
                low = 0
            var high = 500 - i
            var id = tree.insert(low, high)
            model.append(IntervalRecord[Int](id, low, high))
            audit(tree)
        while len(model):
            var index = 0
            # Repeated deletion of actual subtree maxima, mixed with roots
            # (including two-child successor replacement) and interior records.
            if len(model) % 3 == 0:
                var root_id = tree._node(tree._root)[].key.id
                for i in range(len(model)):
                    if model[i].id == root_id:
                        index = i
            elif len(model) % 3 == 1:
                index = len(model) // 2
            assert_true(tree.remove(model[index].id))
            _ = model.pop(index)
            audit(tree)
            check_query(tree, model, 400, 500)
            check_query(tree, model, 0, 0)


@fieldwise_init
struct Endpoint(Comparable, Copyable, Movable):
    var value: Int
    var payload: List[String]

    def __lt__(self, other: Self) -> Bool:
        return self.value < other.value

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


def endpoint(value: Int) -> Endpoint:
    var payload: List[String] = [
        "owned endpoint payload exceeding inline string storage"
    ]
    return Endpoint(value, payload^)


def owned_tree() raises -> IntervalOverlapTree[Endpoint]:
    var tree = IntervalOverlapTree[Endpoint]()
    for i in range(60):
        var low = endpoint(i)
        var high = endpoint(200 - i)
        _ = tree.insert(low, high)
        low.payload.clear()
        high.payload.clear()
        audit(tree)
    return tree^


def test_owned_copy_move_and_strings() raises:
    var tree = owned_tree()
    var copied = tree.copy()
    var result = tree.find_any_overlap(endpoint(45), endpoint(55))
    result.value().low.payload.clear()
    result.value().high.payload.clear()
    var returned = tree.all_overlaps(endpoint(45), endpoint(55))
    returned[0].low.payload.clear()
    var unchanged = tree.all_overlaps(endpoint(-100), endpoint(200))
    for record in unchanged:
        assert_equal(len(record.low.payload), 1)
        assert_equal(len(record.high.payload), 1)
    tree.clear()
    audit(copied)
    var values = copied.all_overlaps(endpoint(-100), endpoint(200))
    assert_equal(len(values), 60)
    for value in values:
        assert_equal(len(value.low.payload), 1)
        assert_equal(len(value.high.payload), 1)
    var moved = copied^
    var assigned = owned_tree()
    assigned = moved.copy()
    for i in range(60):
        assert_true(moved.remove(i))
        audit(moved)
    audit(assigned)
    assert_equal(len(assigned), 60)
    assigned.clear()
    assert_equal(len(values[0].high.payload), 1)
    var strings = IntervalOverlapTree[String]()
    var id = strings.insert("alpha", "omega")
    _ = strings.insert("omega", "omega")
    audit(strings)
    assert_equal(len(strings.all_overlaps("omega", "zeta")), 2)
    assert_true(strings.remove(id))
    audit(strings)
    assert_true(Bool(strings.find_any_overlap("omega", "omega")))


def test_small_permutations() raises:
    var orders = permutations()
    for insertion in orders:
        var original = IntervalOverlapTree[Int]()
        var model = List[IntervalRecord[Int]]()
        for i in insertion:
            # Identical lows plus nesting force serial tie-breaking.
            var low = i // 2
            var high = 5 - i
            var id = original.insert(low, high)
            model.append(IntervalRecord[Int](id, low, high))
            audit(original)
        for deletion in orders:
            var tree = original.copy()
            var live = model.copy()
            for i in deletion:
                var id = model[i].id
                assert_true(tree.remove(id))
                for j in range(len(live)):
                    if live[j].id == id:
                        _ = live.pop(j)
                        break
                audit(tree)
                for low in range(-1, 7):
                    for high in range(low, 7):
                        check_query(tree, live, low, high)


@fieldwise_init
struct Counted(Comparable, Copyable, Movable):
    var value: Int
    var comparisons: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.value < other.value

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


def test_all_overlaps_skips_unrelated_records() raises:
    comptime N = 4096
    var calls = ArcPointer(0)
    # Disjoint unit intervals: [4i, 4i+1]. One long interval joins later.
    var tree = IntervalOverlapTree[Counted]()
    for i in range(N):
        var j = i * 1237 % N
        _ = tree.insert(Counted(4 * j, calls), Counted(4 * j + 1, calls))
    for step in range(2):
        for start in [-9, 0, 2, 4 * (N // 2) + 2, 4 * N - 4, 4 * N + 9]:
            for width in [0, 1, 9, 400]:
                var expected = 0
                for i in range(N):
                    expected += Int(
                        4 * i <= start + width and start <= 4 * i + 1
                    )
                expected += Int(step and start <= 4 * N and start + width >= 0)
                calls[] = 0
                var found = tree.all_overlaps(
                    Counted(start, calls), Counted(start + width, calls)
                )
                # Three comparisons at each of 2 log2(n+1) levels, plus slack.
                assert_true(calls[] <= 100 * (expected + 1))
                assert_equal(len(found), expected)
        _ = tree.insert(Counted(0, calls), Counted(4 * N, calls))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
