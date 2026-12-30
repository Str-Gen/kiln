from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)

from datastructures import AVLTree
from datastructures.avl_tree import _Link


def check_model(tree: AVLTree[Int], present: List[Bool]) raises:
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
    if count > 0:
        assert_equal(tree.minimum(), actual[0])
        assert_equal(tree.maximum(), actual[count - 1])


def test_empty_duplicates_and_clear() raises:
    var tree = AVLTree[Int]()
    assert_equal(len(tree), 0)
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
    var tree = AVLTree[Int]()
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
        var original = AVLTree[Int]()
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


def test_mixed_operations_against_model() raises:
    var tree = AVLTree[Int]()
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
        var tree = AVLTree[Int]()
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
    var tree = AVLTree[String]()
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
    var tree = AVLTree[Record]()
    assert_true(tree.insert(Record(2, "original")))
    assert_false(tree.insert(Record(2, "duplicate")))
    assert_true(tree.insert(Record(1, "left")))
    assert_true(tree.insert(Record(3, "right")))
    var values = tree.to_list()
    assert_equal(values[1].label, "original")
    assert_true(Record(2, "query") in tree)
    assert_true(tree.remove(Record(2, "query")))
    assert_equal(tree.maximum().label, "right")
    var other = tree.copy()
    tree.clear()
    assert_equal(len(other), 2)


def visit[
    T: Copyable & Deinitable & Comparable
](
    tree: AVLTree[T],
    link: _Link,
    parent: _Link,
    depth: Int,
    limit: Int,
    mut values: List[T],
) raises -> Tuple[Int, Int]:
    assert_true(depth <= 2 * limit + 1)
    if not link:
        return (0, 0)
    var node = tree._node(link)
    assert_true(node[].parent == parent)
    var left = visit(tree, node[].left, link, depth + 1, limit, values)
    values.append(node[].key.copy())
    var right = visit(tree, node[].right, link, depth + 1, limit, values)
    assert_true(abs(left[0] - right[0]) <= 1)
    var height = 1 + max(left[0], right[0])
    assert_equal(node[].height, height)
    return (height, 1 + left[1] + right[1])


def audit[T: Copyable & Deinitable & Comparable](tree: AVLTree[T]) raises:
    # Independently recompute heights and ordering, never trust cached heights.
    var limit = 0
    var power = 1
    while power < len(tree) + 1:
        power *= 2
        limit += 1
    var values = List[T]()
    var summary = visit(tree, tree._root, None, 0, limit, values)
    assert_equal(summary[1], len(tree))
    assert_true(summary[0] <= 2 * limit)
    for i in range(1, len(values)):
        assert_true(values[i - 1] < values[i])
    var actual = tree.to_list()
    assert_equal(len(actual), len(values))
    for i in range(len(values)):
        assert_true(actual[i] == values[i])


def test_rotations_and_alternating_extreme_deletion() raises:
    # All four AVL insertion rotations, then repeated deletion repairs.
    for order in [[3, 2, 1], [1, 2, 3], [3, 1, 2], [1, 3, 2]]:
        var tree = AVLTree[Int]()
        for key in order:
            assert_true(tree.insert(key))
            audit(tree)
    var tree = AVLTree[Int]()
    for key in range(257):
        _ = tree.insert(key)
        audit(tree)
    for i in range(257):
        var key = tree.minimum()
        if i % 2:
            key = tree.maximum()
        assert_true(tree.remove(key))
        audit(tree)


def take_tree(var tree: AVLTree[String]) -> AVLTree[String]:
    return tree^


def test_move_and_assignment() raises:
    var first = AVLTree[String]()
    _ = first.insert("old")
    var replacement = AVLTree[String]()
    _ = replacement.insert("new")
    first = replacement^
    assert_equal(len(first), 1)
    assert_equal(first.minimum(), "new")
    var moved = take_tree(first^)
    assert_true("new" in moved)
    var copied = moved.copy()
    moved.clear()
    assert_equal(copied.maximum(), "new")


def assert_root_key(tree: AVLTree[Int], expected: Int) raises:
    # Keep the tree borrowed while inspecting its private untracked node link.
    assert_equal(tree._node(tree._root)[].key, expected)


def test_deletion_with_balanced_heavy_child() raises:
    for order in [[4, 2, 5, 1, 3], [2, 1, 4, 3, 5]]:
        var tree = AVLTree[Int]()
        for key in order:
            _ = tree.insert(key)
        if order[0] == 4:
            assert_true(tree.remove(5))
        else:
            assert_true(tree.remove(1))
        audit(tree)
        assert_root_key(tree, 2 if order[0] == 4 else 4)


def test_bounds_against_scan_and_read_only_queries() raises:
    var tree = AVLTree[Int]()
    var present = List[Bool](length=101, fill=False)
    var state = UInt64(20260930)
    for step in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var index = Int((state >> 32) % 101)
        var key = index - 50
        if step % 257 == 0:
            tree.clear()
            for i in range(101):
                present[i] = False
        elif (state >> 16) % 3 < 2:
            assert_equal(tree.insert(key), not present[index])
            present[index] = True
        else:
            assert_equal(tree.remove(key), present[index])
            present[index] = False
        audit(tree)
        var root = tree._root
        for q in range(-52, 53):
            var lower = Optional[Int]()
            var upper = Optional[Int]()
            for i in range(101):
                if present[i] and i - 50 >= q and not lower:
                    lower = i - 50
                if present[i] and i - 50 > q and not upper:
                    upper = i - 50
            var got_lower = tree.lower_bound(q)
            var got_upper = tree.upper_bound(q)
            assert_equal(Bool(got_lower), Bool(lower))
            assert_equal(Bool(got_upper), Bool(upper))
            if lower:
                assert_equal(got_lower.value(), lower.value())
            if upper:
                assert_equal(got_upper.value(), upper.value())
        assert_true(tree._root == root)


def test_owned_successor_and_bound_snapshots() raises:
    var tree = AVLTree[Record]()
    for key in [40, 20, 70, 10, 30, 50, 80, 45, 60, 47]:
        _ = tree.insert(
            Record(
                key,
                String(
                    (
                        "long independently owned payload beyond inline string"
                        " storage: "
                    ),
                    key,
                ),
            )
        )
    assert_false(tree.insert(Record(40, "duplicate")))
    var saved = tree.lower_bound(Record(40, "lookup"))
    var other = tree.copy()
    assert_true(tree._root != other._root)
    for key in [40, 70, 10, 20, 80, 45, 47, 30, 50, 60]:
        assert_true(tree.remove(Record(key, "query")))
        audit(tree)
    audit(other)
    assert_equal(len(other), 10)
    other.clear()
    assert_equal(saved.value().priority, 40)
    assert_equal(
        saved.value().label,
        String(
            "long independently owned payload beyond inline string storage: ",
            40,
        ),
    )
    assert_false(Bool(tree.upper_bound(Record(40, "empty"))))


@fieldwise_init
struct Descending(Comparable, Copyable, Movable):
    var key: Int

    def __lt__(self, other: Self) -> Bool:
        return self.key > other.key

    def __eq__(self, other: Self) -> Bool:
        return self.key == other.key


def test_reverse_order_and_integer_limits() raises:
    var tree = AVLTree[Descending]()
    for key in [0, Int.max, Int.min, 1, -1]:
        _ = tree.insert(Descending(key))
        audit(tree)
    assert_equal(tree.minimum().key, Int.max)
    assert_equal(tree.maximum().key, Int.min)
    assert_equal(tree.lower_bound(Descending(0)).value().key, 0)
    assert_equal(tree.upper_bound(Descending(0)).value().key, -1)
    assert_false(Bool(tree.upper_bound(Descending(Int.min))))
    for key in [Int.max, Int.min, 0, -1, 1]:
        assert_true(tree.remove(Descending(key)))
        audit(tree)


def test_search_tree_operations_against_model() raises:
    var tree = AVLTree[Int]()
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
