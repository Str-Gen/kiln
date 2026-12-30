from std.testing import (
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
    TestSuite,
)

from datastructures import Treap


def check_model(tree: Treap[Int], present: List[Bool]) raises:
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
    var tree = Treap[Int]()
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
    # Leaf, one-child and two-child removals with root changes. Arena
    # compaction relocates both ancestors and children.
    var tree = Treap[Int]()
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
        var original = Treap[Int]()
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
    var tree = Treap[Int]()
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
    comptime N = 2048
    for descending in range(2):
        var tree = Treap[Int]()
        for i in range(N):
            var key = i
            if descending:
                key = N - 1 - i
            assert_true(tree.insert(key))
        var values = tree.to_list()
        for i in range(N):
            assert_equal(values[i], i)
        assert_true(0 in tree)
        assert_true(N - 1 in tree)
        for i in range(N):
            assert_true(tree.remove(i))
        assert_equal(len(tree), 0)
        # Also exercise destruction of a nonempty tree.
        for i in range(N):
            _ = tree.insert(i)


def test_strings_and_copy_independence() raises:
    var tree = Treap[String]()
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
    var tree = Treap[Record]()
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


def test_search_tree_operations_against_model() raises:
    var tree = Treap[Int]()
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


def audit[
    T: Copyable & Deinitable & Comparable,
    priority: def(UInt64) thin -> UInt64,
](tree: Treap[T, priority]) raises:
    # Independent reachability, backlinks, global BST order and heap audit.
    var n = len(tree)
    if n == 0:
        assert_equal(tree._root, -1)
        return
    assert_true(0 <= tree._root < n)
    assert_equal(tree._nodes[tree._root].parent, -1)
    var seen = List[Bool](length=n, fill=False)
    var stack: List[Int] = [tree._root]
    var count = 0
    while len(stack):
        var i = stack.pop()
        assert_true(0 <= i < n)
        assert_false(seen[i])
        seen[i] = True
        count += 1
        for child in [tree._nodes[i].left, tree._nodes[i].right]:
            if child == -1:
                continue
            assert_true(0 <= child < n)
            assert_equal(tree._nodes[child].parent, i)
            var parent_priority = tree._nodes[i].priority
            var child_priority = tree._nodes[child].priority
            assert_true(parent_priority <= child_priority)
            if parent_priority == child_priority:
                assert_true(tree._nodes[i].key < tree._nodes[child].key)
            stack.append(child)
    assert_equal(count, n)
    # Traverse independently using an explicit stack; every adjacent pair must
    # be strictly ordered, which checks ancestor constraints as well as links.
    var ordered = List[Int]()
    var current = tree._root
    while current != -1 or len(stack):
        while current != -1:
            stack.append(current)
            current = tree._nodes[current].left
        current = stack.pop()
        if len(ordered):
            assert_true(
                tree._nodes[ordered[len(ordered) - 1]].key
                < tree._nodes[current].key
            )
        ordered.append(current)
        current = tree._nodes[current].right
    assert_equal(len(ordered), n)


def constant_priority(state: UInt64) -> UInt64:
    return 0


def identity_priority(state: UInt64) -> UInt64:
    return state


def test_collisions_deep_chains_and_compaction() raises:
    for descending in range(2):
        var tree = Treap[Int, constant_priority]()
        for i in range(2048):
            var key = i
            if descending:
                key = 2047 - i
            assert_true(tree.insert(key))
        audit(tree)
        assert_equal(tree._nodes[tree._root].key, 0)
        # Alternate interior removal and root removal to relocate live nodes.
        for i in range(1024):
            assert_true(tree.remove(2047 - i))
            assert_true(tree.remove(i))
            if i % 127 == 0:
                audit(tree)
        audit(tree)
        # Destruction of a deep tree must not recurse either.
        for i in range(2048):
            _ = tree.insert(i)
        var clone = tree.copy()
        tree.clear()
        audit(clone)
        assert_equal(len(clone), 2048)


def test_seed_stream_copy_move_and_read_only_queries() raises:
    var tree = Treap[Int]()
    _ = tree.insert(9)
    assert_equal(tree._nodes[0].priority, UInt64(0xE220A8397B1DCDAF))
    _ = tree.insert(3)
    assert_equal(tree._nodes[1].priority, UInt64(0x6E789E6AA1B965F4))
    var state = tree._state
    var root = tree._root
    assert_false(tree.insert(9))
    assert_false(tree.remove(12))
    assert_true(9 in tree)
    _ = tree.minimum()
    _ = tree.maximum()
    _ = tree.to_list()
    assert_equal(tree._state, state)
    assert_equal(tree._root, root)
    var clone = tree.copy()
    _ = tree.insert(7)
    _ = clone.insert(7)
    assert_equal(tree._state, clone._state)
    assert_equal(tree._nodes[2].priority, clone._nodes[2].priority)
    assert_equal(tree._root, clone._root)
    var moved = clone^
    audit(moved)
    tree.clear()
    assert_equal(len(moved), 3)
    var continued = tree._state
    _ = tree.insert(1)
    assert_equal(tree._state, continued + UInt64(0x9E3779B97F4A7C15))
    var wrapped = Treap[Int, identity_priority](UInt64.max)
    _ = wrapped.insert(1)
    assert_equal(wrapped._nodes[0].priority, UInt64(0x9E3779B97F4A7C14))
    audit(wrapped)


def test_many_seeds_and_root_erasure() raises:
    for seed in [UInt64(0), UInt64(1), UInt64(20260930), UInt64.max]:
        var tree = Treap[Int](seed)
        for i in range(257):
            _ = tree.insert((i * 97) % 257)
            audit(tree)
        while len(tree):
            var key = tree._nodes[tree._root].key
            assert_true(tree.remove(key))
            audit(tree)


def test_owned_keys_across_rotations_and_limits() raises:
    var tree = Treap[Record, constant_priority]()
    for i in range(200, -1, -1):
        _ = tree.insert(Record(i, String(i)))
    var snapshot = tree.to_list()
    var clone = tree.copy()
    for i in range(0, 201, 2):
        assert_true(tree.remove(Record(i, "query")))
        audit(tree)
    tree.clear()
    assert_equal(snapshot[100].label, "100")
    assert_equal(clone.minimum().label, "0")
    assert_equal(clone.maximum().label, "200")
    audit(clone)
    var limits = Treap[Int]()
    _ = limits.insert(Int.min)
    _ = limits.insert(Int.max)
    _ = limits.insert(0)
    assert_equal(limits.minimum(), Int.min)
    assert_equal(limits.maximum(), Int.max)
    audit(limits)
