from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)

from datastructures import RedBlackTree
from datastructures.red_black_tree import _Link


def check_model(tree: RedBlackTree[Int], present: List[Bool]) raises:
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
    var tree = RedBlackTree[Int]()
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
    var tree = RedBlackTree[Int]()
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
        var original = RedBlackTree[Int]()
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
    var tree = RedBlackTree[Int]()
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
        var tree = RedBlackTree[Int]()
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
    var tree = RedBlackTree[String]()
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
    var tree = RedBlackTree[Record]()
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


def visit(
    tree: RedBlackTree[Int], link: _Link, parent: _Link, depth: Int, limit: Int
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
    var height = left[1]
    if right[1] > height:
        height = right[1]
    return (left[0] + Int(not node[].red), height + 1, left[2] + right[2] + 1)


def audit(tree: RedBlackTree[Int]) raises:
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
        var tree = RedBlackTree[Int]()
        for key in order:
            assert_true(tree.insert(key))
            audit(tree)
    var tree = RedBlackTree[Int]()
    for key in range(257):
        _ = tree.insert(key)
        audit(tree)
    for i in range(257):
        var key = tree.minimum()
        if i % 2:
            key = tree.maximum()
        assert_true(tree.remove(key))
        audit(tree)


def take_tree(var tree: RedBlackTree[String]) -> RedBlackTree[String]:
    return tree^


def test_move_and_assignment() raises:
    var first = RedBlackTree[String]()
    _ = first.insert("old")
    var replacement = RedBlackTree[String]()
    _ = replacement.insert("new")
    first = replacement^
    assert_equal(len(first), 1)
    assert_equal(first.minimum(), "new")
    var moved = take_tree(first^)
    assert_true("new" in moved)
    var copied = moved.copy()
    moved.clear()
    assert_equal(copied.maximum(), "new")


def test_search_tree_operations_against_model() raises:
    var tree = RedBlackTree[Int]()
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


def precedes(item: Int, key: Int) -> Bool:
    return item < key


def test_bulk_cut_and_concat() raises:
    # Every size crosses several black heights, and every cut position is
    # exercised, including both empty sides.
    for n in range(70):
        for cut in range(n + 1):
            var source = List[Int](length=n, fill_with=lambda i: n - 1 - i)

            def take() {mut source} -> Int:
                return source.pop()

            var tree = RedBlackTree[Int]._bulk(n, take)
            audit(tree)
            var rest = tree._cut[precedes](cut)
            tree._size = cut
            rest._size = n - cut
            audit(tree)
            audit(rest)
            var low = tree.to_list()
            var high = rest.to_list()
            assert_equal(len(low), cut)
            assert_equal(len(high), n - cut)
            for i in range(cut):
                assert_equal(low[i], i)
            for i in range(n - cut):
                assert_equal(high[i], cut + i)
            tree._concat(rest^)
            tree._size = n
            audit(tree)
            var joined = tree.to_list()
            for i in range(n):
                assert_equal(joined[i], i)


def test_cut_and_concat_after_random_updates() raises:
    comptime N = 600
    var tree = RedBlackTree[Int]()
    var present = List[Bool](length=N, fill=False)
    var size = 0
    var state = UInt64(20261230)
    for _ in range(1500):
        for _ in range(8):
            state = state * 6364136223846793005 + 1442695040888963407
            var key = Int((state >> 32) % N)
            if (state >> 20) % 3 != 0:
                size += Int(tree.insert(key))
                present[key] = True
            else:
                size -= Int(tree.remove(key))
                present[key] = False
        # Drop one key range through two cuts, as range deletion does.
        var low = Int((state >> 40) % N)
        var high = min(N, low + Int((state >> 50) % 40))
        var middle = tree._cut[precedes](low)
        var rest = middle._cut[precedes](high)
        middle._size = 0
        for key in range(low, high):
            middle._size += Int(present[key])
            size -= Int(present[key])
            present[key] = False
        audit(middle)
        tree._concat(rest^)
        tree._size = size
        audit(tree)
        check_model(tree, present)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
