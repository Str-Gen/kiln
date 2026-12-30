from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)

from datastructures import SplayTree


def check_model(tree: SplayTree[Int], present: List[Bool]) raises:
    audit(tree)
    var actual = tree.to_list()
    var count = 0
    for key in range(len(present)):
        if present[key]:
            assert_true(count < len(actual))
            assert_equal(actual[count], key)
            count += 1
    assert_equal(len(tree), count)
    assert_equal(len(actual), count)


def test_empty_duplicates_and_clear() raises:
    var tree = SplayTree[Int]()
    assert_equal(len(tree), 0)
    assert_equal(len(tree.to_list()), 0)
    assert_false(tree.contains(3))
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
    # Join both subtrees, empty sides, and compact relocated roots/children.
    var tree = SplayTree[Int]()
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
        var original = SplayTree[Int]()
        for key in insertion:
            assert_true(original.insert(key))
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
    var tree = SplayTree[Int]()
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
            assert_equal(tree.contains(key), present[key])
        check_model(tree, present)


def test_skewed_trees() raises:
    comptime N = 10000
    for descending in range(2):
        var tree = SplayTree[Int]()
        for i in range(N):
            var key = i
            if descending:
                key = N - 1 - i
            assert_true(tree.insert(key))
        var values = tree.to_list()
        for i in range(N):
            assert_equal(values[i], i)
        assert_true(tree.contains(0))
        assert_true(tree.contains(N - 1))
        for i in range(N):
            assert_true(tree.remove(i))
        assert_equal(len(tree), 0)
        # Also exercise destruction of a nonempty skewed tree.
        for i in range(N):
            _ = tree.insert(i)


def test_strings_and_copy_independence() raises:
    var tree = SplayTree[String]()
    _ = tree.insert("pear")
    _ = tree.insert("apple")
    _ = tree.insert("plum")
    var other = tree.copy()
    assert_true(other.remove("pear"))
    _ = other.insert("banana")
    assert_true(tree.contains("pear"))
    assert_false(tree.contains("banana"))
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
    var tree = SplayTree[Record]()
    assert_true(tree.insert(Record(2, "original")))
    assert_false(tree.insert(Record(2, "duplicate")))
    assert_true(tree.insert(Record(1, "left")))
    assert_true(tree.insert(Record(3, "right")))
    var values = tree.to_list()
    assert_equal(values[1].label, "original")
    assert_true(tree.contains(Record(2, "query")))
    assert_true(tree.remove(Record(2, "query")))
    assert_equal(tree.maximum().label, "right")
    var other = tree.copy()
    tree.clear()
    assert_equal(len(other), 2)


def audit[T: Copyable & Deinitable & Comparable](tree: SplayTree[T]) raises:
    # Check links before traversing them: corruption fails instead of looping.
    if len(tree) == 0:
        assert_equal(tree._root, -1)
        return
    assert_true(0 <= tree._root < len(tree))
    assert_equal(tree._nodes[tree._root].parent, -1)
    var seen = List[Bool](length=len(tree), fill=False)
    var stack = List[Int]()
    stack.append(tree._root)
    var count = 0
    while len(stack):
        var index = stack.pop()
        assert_false(seen[index])
        seen[index] = True
        count += 1
        for child in [tree._nodes[index].left, tree._nodes[index].right]:
            if child != -1:
                assert_true(0 <= child < len(tree))
                assert_equal(tree._nodes[child].parent, index)
                stack.append(child)
    assert_equal(count, len(tree))
    var values = tree.to_list()
    assert_equal(len(values), count)
    for i in range(1, count):
        assert_true(values[i - 1] < values[i])


def test_splaying_hits_misses_and_extrema() raises:
    # Enumerate shapes and queries; determine the expected last visit before
    # calling the public operation. No query in audit alters the shape.
    var orders = permutations()
    for order in orders:
        var original = SplayTree[Int]()
        for key in order:
            assert_true(original.insert(key * 2))
            assert_equal(original._nodes[original._root].key, key * 2)
            audit(original)
        for query in range(-1, 8):
            var tree = original.copy()
            var current = tree._root
            var last = -1
            while current != -1:
                last = current
                if query < tree._nodes[current].key:
                    current = tree._nodes[current].left
                elif tree._nodes[current].key < query:
                    current = tree._nodes[current].right
                else:
                    break
            assert_equal(tree.contains(query), current != -1)
            assert_equal(tree._root, last)
            audit(tree)
            if current == -1:
                tree = original.copy()
                assert_false(tree.remove(query))
                assert_equal(tree._root, last)
                audit(tree)
            else:
                tree = original.copy()
                assert_false(tree.insert(query))
                assert_equal(tree._root, last)
                audit(tree)
        assert_equal(original.minimum(), 0)
        assert_equal(original._nodes[original._root].key, 0)
        assert_equal(original.maximum(), 6)
        assert_equal(original._nodes[original._root].key, 6)
        audit(original)


def test_hot_keys_move_and_numeric_limits() raises:
    var tree = SplayTree[Int]()
    for i in range(1000):
        _ = tree.insert(i)
    for i in range(1000):
        assert_true(tree.contains(500))
        assert_equal(tree._nodes[tree._root].key, 500)
        assert_true(tree.contains((i % 2) * 999))
    audit(tree)
    var moved = tree^
    assert_equal(len(moved), 1000)
    moved.clear()
    for key in [Int.min, 0, Int.max]:
        assert_true(moved.insert(key))
    assert_equal(moved.minimum(), Int.min)
    assert_equal(moved.maximum(), Int.max)
    assert_true(moved.remove(0))
    audit(moved)


def test_double_rotations_preserve_splay_shape() raises:
    # A move-to-root loop also passes root/membership tests but lacks the
    # splay access bound. These mirrored zig-zigs require parent-first order.
    for mirror in range(2):
        var tree = SplayTree[Int]()
        for i in range(3):
            _ = tree.insert(i if mirror == 0 else 2 - i)
        assert_true(tree.contains(0 if mirror == 0 else 2))
        var root = tree._root
        var middle = (
            tree._nodes[root].right if mirror == 0 else tree._nodes[root].left
        )
        assert_equal(tree._nodes[middle].key, 1)
        var end = (
            tree._nodes[middle].right if mirror
            == 0 else tree._nodes[middle].left
        )
        assert_equal(tree._nodes[end].key, 2 if mirror == 0 else 0)
        audit(tree)


def test_search_tree_operations_against_model() raises:
    var tree = SplayTree[Int]()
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
