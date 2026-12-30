from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)

from datastructures import OrderStatisticTree
from datastructures.order_statistic_tree import _Link


def check_model(tree: OrderStatisticTree[Int], present: List[Bool]) raises:
    audit(tree)
    var actual = tree.to_list()
    var count = 0
    for key in range(len(present)):
        assert_equal(key in tree, present[key])
        if present[key]:
            assert_true(count < len(actual))
            assert_equal(actual[count], key)
            count += 1
    assert_equal(len(tree), count)
    assert_equal(len(actual), count)
    # The model is constructed solely from independent membership flags.
    var model = List[Int]()
    for key in range(len(present)):
        if present[key]:
            model.append(key)
    check_ranks(tree, model)
    if count > 0:
        assert_equal(tree.minimum(), actual[0])
        assert_equal(tree.maximum(), actual[count - 1])


def check_ranks(tree: OrderStatisticTree[Int], model: List[Int]) raises:
    for i in range(len(model)):
        assert_equal(tree.select(i), model[i])
    for key in range(-2, 102):
        var expected = 0
        for value in model:
            expected += Int(value < key)
        assert_equal(tree.rank(key), expected)
    with assert_raises():
        _ = tree.select(-1)
    with assert_raises():
        _ = tree.select(len(model))
    with assert_raises():
        _ = tree.select(len(model) + 10)


def test_empty_duplicates_and_clear() raises:
    var tree = OrderStatisticTree[Int]()
    assert_equal(len(tree), 0)
    check_ranks(tree, List[Int]())
    assert_equal(len(tree.to_list()), 0)
    assert_false(3 in tree)
    assert_false(tree.remove(3))
    with assert_raises():
        _ = tree.minimum()
    with assert_raises():
        _ = tree.maximum()
    assert_true(tree.insert(3))
    assert_false(tree.insert(3))
    assert_equal(len(tree), 1)
    assert_equal(tree.minimum(), 3)
    assert_equal(tree.maximum(), 3)
    assert_true(tree.remove(3))
    assert_false(tree.remove(3))
    assert_true(tree.insert(-5))
    assert_true(tree.insert(9))
    assert_equal(tree.minimum(), -5)
    tree.clear()
    tree.clear()
    assert_equal(len(tree), 0)
    assert_true(tree.insert(7))
    assert_equal(tree.minimum(), 7)


def test_deletion_shapes() raises:
    # Exercise successor deletion, leaf/one-child cases, and root changes.
    var tree = OrderStatisticTree[Int]()
    var present = List[Bool](length=100, fill=False)
    for key in [40, 20, 70, 10, 30, 50, 80, 45, 60, 47]:
        _ = tree.insert(key)
        present[key] = True
    for key in [40, 70, 10, 20, 80, 45, 47, 30, 50, 60]:
        assert_true(tree.remove(key))
        present[key] = False
        check_model(tree, present)


def permutations() -> List[List[Int]]:
    var result = List[List[Int]]()
    for a in range(4):
        for b in range(4):
            for c in range(4):
                for d in range(4):
                    if (
                        a != b
                        and a != c
                        and a != d
                        and b != c
                        and b != d
                        and c != d
                    ):
                        var order: List[Int] = [a, b, c, d]
                        result.append(order^)
    return result^


def test_all_small_insertion_and_deletion_orders() raises:
    var orders = permutations()
    assert_equal(len(orders), 24)
    for insertion in orders:
        var original = OrderStatisticTree[Int]()
        for key in insertion:
            assert_true(original.insert(key))
            audit(original)
        for deletion in orders:
            var tree = original.copy()
            var present = List[Bool](length=4, fill=True)
            check_model(tree, present)
            for key in deletion:
                assert_true(tree.remove(key))
                present[key] = False
                check_model(tree, present)
        assert_equal(len(original), 4)


def check_structural_copy[
    T: Copyable & Deinitable & Comparable
](
    original: OrderStatisticTree[T],
    copied: OrderStatisticTree[T],
    source: _Link,
    target: _Link,
) raises:
    assert_equal(Bool(source), Bool(target))
    if not source:
        return
    assert_true(source != target)
    var a = original._node(source)
    var b = copied._node(target)
    assert_false(a[].key < b[].key)
    assert_false(b[].key < a[].key)
    assert_equal(a[].red, b[].red)
    assert_equal(a[].subtree_size, b[].subtree_size)
    check_structural_copy(original, copied, a[].left, b[].left)
    check_structural_copy(original, copied, a[].right, b[].right)


def exhaustive_updates(
    tree: OrderStatisticTree[Int], present: List[Bool], remaining: Int
) raises:
    if remaining == 0:
        return
    for operation in range(6):
        var next_tree = tree.copy()
        check_structural_copy(tree, next_tree, tree._root, next_tree._root)
        var next_present = present.copy()
        var key = operation // 2
        if operation % 2 == 0:
            assert_equal(next_tree.insert(key), not next_present[key])
            next_present[key] = True
        else:
            assert_equal(next_tree.remove(key), next_present[key])
            next_present[key] = False
        check_model(next_tree, next_present)
        exhaustive_updates(next_tree, next_present, remaining - 1)
        # A mutation of a copy must leave its source intact.
        check_model(tree, present)


def test_exhaustive_interleaved_updates() raises:
    # All 6^5 insert/remove sequences on three keys, including no-op updates.
    var tree = OrderStatisticTree[Int]()
    var present = List[Bool](length=3, fill=False)
    exhaustive_updates(tree, present, 5)


def test_mixed_operations_against_model() raises:
    var tree = OrderStatisticTree[Int]()
    var present = List[Bool](length=67, fill=False)
    var state = UInt64(0x12345678)
    for _ in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int((state >> 32) % 67)
        var operation = Int((state >> 16) % 3)
        if operation == 0:
            assert_equal(tree.insert(key), not present[key])
            present[key] = True
        elif operation == 1:
            assert_equal(tree.remove(key), present[key])
            present[key] = False
        else:
            assert_equal(key in tree, present[key])
        check_model(tree, present)


def test_monotone_inputs() raises:
    comptime N = 4096
    for descending in range(2):
        var tree = OrderStatisticTree[Int]()
        for i in range(N):
            var key = i
            if descending:
                key = N - 1 - i
            assert_true(tree.insert(key))
            if i % 128 == 0:
                audit(tree)
        audit(tree)
        var values = tree.to_list()
        for i in range(N):
            assert_equal(values[i], i)
            assert_equal(tree.select(i), i)
            assert_equal(tree.rank(i), i)
        assert_true(0 in tree)
        assert_true(N - 1 in tree)
        for i in range(N):
            assert_true(tree.remove(i))
            if i % 128 == 0:
                audit(tree)
        assert_equal(len(tree), 0)
        # Also exercise destruction of a nonempty tree.
        for i in range(N):
            _ = tree.insert(i)


def test_strings_and_copy_independence() raises:
    var tree = OrderStatisticTree[String]()
    _ = tree.insert("pear")
    _ = tree.insert("apple")
    _ = tree.insert("plum")
    var other = tree.copy()
    assert_true(other.remove("pear"))
    _ = other.insert("banana")
    assert_true("pear" in tree)
    assert_false("banana" in tree)
    var values = tree.to_list()
    values[0] = "changed"
    assert_equal(tree.minimum(), "apple")
    assert_equal(tree.maximum(), "plum")
    other.clear()
    assert_equal(len(tree), 3)


@fieldwise_init
struct Record(Comparable, Copyable, Movable):
    var priority: Int
    var label: String

    def __lt__(self, other: Self) -> Bool:
        return self.priority < other.priority

    def __eq__(self, other: Self) -> Bool:
        return self.priority == other.priority and self.label == other.label


def test_order_equivalence_and_owned_keys() raises:
    var tree = OrderStatisticTree[Record]()
    assert_true(tree.insert(Record(2, "original")))
    assert_false(tree.insert(Record(2, "duplicate")))
    assert_true(tree.insert(Record(1, "left")))
    assert_true(tree.insert(Record(3, "right")))
    audit(tree)
    var values = tree.to_list()
    assert_equal(values[1].label, "original")
    assert_equal(tree.rank(Record(2, "query")), 1)
    assert_equal(tree.rank(Record(4, "absent")), 3)
    var selected = tree.select(1)
    selected.label = "changed"
    assert_equal(tree.select(1).label, "original")
    assert_true(Record(2, "query") in tree)
    assert_true(tree.remove(Record(2, "query")))
    audit(tree)
    assert_equal(tree.maximum().label, "right")
    var other = tree.copy()
    tree.clear()
    assert_equal(len(other), 2)
    assert_equal(other.select(1).label, "right")
    assert_equal(other.rank(Record(3, "query")), 1)


def visit[
    T: Copyable & Deinitable & Comparable
](
    tree: OrderStatisticTree[T],
    link: _Link,
    parent: _Link,
    depth: Int,
    limit: Int,
) raises -> Tuple[Int, Int, Int]:
    assert_true(depth <= 2 * limit + 1)
    if not link:
        return (1, 0, 0)
    var node = tree._node(link)
    assert_equal(node[].parent == parent, True)
    if node[].red:
        assert_false(tree._red(node[].left))
        assert_false(tree._red(node[].right))
    var left = visit(tree, node[].left, link, depth + 1, limit)
    var right = visit(tree, node[].right, link, depth + 1, limit)
    assert_equal(left[0], right[0])
    assert_equal(node[].subtree_size, 1 + left[2] + right[2])
    var height = left[1]
    if right[1] > height:
        height = right[1]
    return (left[0] + Int(not node[].red), height + 1, left[2] + right[2] + 1)


def audit[
    T: Copyable & Deinitable & Comparable
](tree: OrderStatisticTree[T]) raises:
    # Independent checker: topology, ordering, equal black heights, no red/red
    # edges, black root, size, and the logarithmic height bound.
    var limit = 0
    var power = 1
    while power < len(tree) + 1:
        power *= 2
        limit += 1

    assert_false(tree._red(tree._root))
    var summary = visit(tree, tree._root, None, 0, limit)
    assert_equal(summary[2], len(tree))
    assert_true(summary[1] <= 2 * limit)
    var values = tree.to_list()
    assert_equal(len(values), len(tree))
    for i in range(1, len(values)):
        assert_true(values[i - 1] < values[i])


def test_rotations_and_alternating_extreme_deletion() raises:
    # Both triangle and line insertion cases, their mirrors, and red uncles.
    for order in [[3, 2, 1], [1, 2, 3], [3, 1, 2], [1, 3, 2]]:
        var tree = OrderStatisticTree[Int]()
        for key in order:
            assert_true(tree.insert(key))
            audit(tree)
    var tree = OrderStatisticTree[Int]()
    for key in range(257):
        _ = tree.insert(key)
        audit(tree)
    for i in range(257):
        var key = tree.minimum()
        if i % 2:
            key = tree.maximum()
        assert_true(tree.remove(key))
        audit(tree)


def take_tree(
    var tree: OrderStatisticTree[String],
) -> OrderStatisticTree[String]:
    return tree^


def test_move_and_assignment() raises:
    var first = OrderStatisticTree[String]()
    _ = first.insert("old")
    var replacement = OrderStatisticTree[String]()
    _ = replacement.insert("new")
    first = replacement^
    assert_equal(len(first), 1)
    assert_equal(first.minimum(), "new")
    var moved = take_tree(first^)
    assert_true("new" in moved)
    var copied = moved.copy()
    moved.clear()
    assert_equal(copied.maximum(), "new")
    assert_equal(copied.select(0), "new")
    assert_equal(copied.rank("new"), 0)


def test_sorted_model_with_negative_keys_and_lifecycle() raises:
    var tree = OrderStatisticTree[Int]()
    var model = List[Int]()
    var state = UInt64(0xBAD5EED)
    for iteration in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int((state >> 32) % 101) - 50
        var position = 0
        while position < len(model) and model[position] < key:
            position += 1
        var found = position < len(model) and model[position] == key
        if iteration % 113 == 0:
            var copied = tree.copy()
            audit(copied)
            tree.clear()
            tree = copied^
        if iteration % 257 == 0:
            tree.clear()
            model.clear()
        elif state & 1:
            assert_equal(tree.insert(key), not found)
            if not found:
                model.insert(position, key)
        else:
            assert_equal(tree.remove(key), found)
            if found:
                _ = model.pop(position)
        audit(tree)
        assert_equal(len(tree), len(model))
        for i in range(len(model)):
            assert_equal(tree.select(i), model[i])
        for query in range(-52, 53):
            var expected = 0
            for value in model:
                expected += Int(value < query)
            assert_equal(tree.rank(query), expected)


def test_owned_successor_and_selection_lifetimes() raises:
    var tree = OrderStatisticTree[Record]()
    for key in [40, 20, 70, 10, 30, 50, 80, 45, 60, 47]:
        _ = tree.insert(
            Record(
                key,
                String(
                    (
                        "heap-owned payload that is deliberately longer than"
                        " inline storage: "
                    ),
                    key,
                ),
            )
        )
    var saved = tree.select(0)
    var copied = tree.copy()
    check_structural_copy(tree, copied, tree._root, copied._root)
    var moved = copied^
    for key in [40, 70, 10, 20, 80, 45, 47, 30, 50, 60]:
        assert_true(tree.remove(Record(key, "query")))
        audit(tree)
        var values = tree.to_list()
        for i in range(len(values)):
            assert_equal(tree.select(i).label, values[i].label)
            assert_equal(tree.rank(values[i]), i)
    assert_equal(saved.priority, 10)
    assert_equal(moved.select(0).label, saved.label)
    moved.clear()
    assert_true(saved.label.byte_length() > 32)


def test_integer_extremes_and_empty_ownership() raises:
    var empty = OrderStatisticTree[Int]()
    var copied = empty.copy()
    var tree = copied^
    audit(tree)
    comptime LOW = -9223372036854775807 - 1
    comptime HIGH = 9223372036854775807
    for key in [0, HIGH, LOW]:
        assert_true(tree.insert(key))
        audit(tree)
    assert_equal(tree.rank(LOW), 0)
    assert_equal(tree.rank(LOW + 1), 1)
    assert_equal(tree.rank(HIGH), 2)
    assert_equal(tree.select(0), LOW)
    assert_equal(tree.select(2), HIGH)
    with assert_raises():
        _ = tree.select(LOW)
    with assert_raises():
        _ = tree.select(HIGH)
    for key in [0, LOW, HIGH]:
        assert_true(tree.remove(key))
        audit(tree)
    assert_equal(tree.rank(HIGH), 0)


def test_search_tree_operations_against_model() raises:
    var tree = OrderStatisticTree[Int]()
    with assert_raises():
        _ = tree.minimum()
    with assert_raises():
        _ = tree.maximum()
    assert_false(tree.search(0))
    assert_false(tree.delete(0))
    assert_false(Bool(tree.successor(0)))
    assert_false(Bool(tree.predecessor(0)))
    var present = List[Bool](length=40, fill=False)
    var state = UInt64(97)
    for _ in range(1500):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int((state >> 32) % 40)
        if (state >> 16) % 2 == 0:
            assert_equal(tree.insert(key), not present[key])
            present[key] = True
        else:
            assert_equal(tree.delete(key), present[key])
            present[key] = False
        # Probe stored keys, gaps, and both sides of the whole range.
        for probe in range(-1, 41):
            var after = probe + 1
            while after < 40 and not present[after]:
                after += 1
            var before = probe - 1
            while before >= 0 and not present[before]:
                before -= 1
            var found = 0 <= probe < 40 and present[probe]
            assert_equal(tree.search(probe), found)
            assert_equal(tree.successor(probe).or_else(40), min(after, 40))
            assert_equal(tree.predecessor(probe).or_else(-1), max(before, -1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
