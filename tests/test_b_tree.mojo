from std.testing import assert_equal, assert_true, assert_false, assert_raises
from std.memory import ArcPointer
from datastructures import BTree
from datastructures.b_tree import _Link as Link


# Validator intentionally uses only the representation, never tree search,
# traversal, deletion, or index helpers to determine structural correctness.
def visit[
    T: Copyable & Deinitable & Comparable, t: Int
](
    tree: BTree[T, t],
    link: Link,
    low: Optional[T],
    high: Optional[T],
    root: Bool,
    depth: Int,
    mut leaf_depth: Int,
    mut seen: List[Link],
) raises -> Int:
    assert_true(Bool(link))
    for prior in seen:
        assert_false(prior == link)
    seen.append(link)
    assert_true(depth <= len(tree))
    var node = tree._node(link)
    var k = len(node[].keys)
    assert_true(k >= (1 if root else t - 1))
    assert_true(k <= 2 * t - 1)
    for i in range(k):
        if i:
            assert_true(node[].keys[i - 1] < node[].keys[i])
        if low:
            assert_true(low.value() < node[].keys[i])
        if high:
            assert_true(node[].keys[i] < high.value())
    if len(node[].children) == 0:
        if leaf_depth < 0:
            leaf_depth = depth
        assert_equal(leaf_depth, depth)
        return k
    assert_equal(len(node[].children), k + 1)
    var count = k
    for i in range(k + 1):
        var lower = low.copy()
        var upper = high.copy()
        if i:
            lower = Optional[T](node[].keys[i - 1].copy())
        if i < k:
            upper = Optional[T](node[].keys[i].copy())
        count += visit(
            tree,
            node[].children[i],
            lower,
            upper,
            False,
            depth + 1,
            leaf_depth,
            seen,
        )
    return count


def audit[
    T: Copyable & Deinitable & Comparable, t: Int
](tree: BTree[T, t]) raises:
    if len(tree) == 0:
        assert_false(Bool(tree._root))
        return
    var depth = -1
    var seen = List[Link]()
    assert_equal(
        visit(
            tree, tree._root, Optional[T](), Optional[T](), True, 0, depth, seen
        ),
        len(tree),
    )


# Sorted native list oracle: independent linear search and shifts.
def model_index(model: List[Int], key: Int) -> Int:
    for i in range(len(model)):
        if model[i] >= key:
            return i
    return len(model)


def check[t: Int](tree: BTree[Int, t], model: List[Int]) raises:
    audit(tree)
    assert_equal(len(tree), len(model))
    var values = tree.to_list()
    assert_equal(len(values), len(model))
    for i in range(len(model)):
        assert_equal(values[i], model[i])
        assert_true(model[i] in tree)
    if len(model):
        assert_equal(tree.minimum(), model[0])
        assert_equal(tree.maximum(), model[len(model) - 1])
    else:
        with assert_raises():
            _ = tree.minimum()
        with assert_raises():
            _ = tree.maximum()


def operation[
    t: Int
](mut tree: BTree[Int, t], mut model: List[Int], op: Int, key: Int) raises:
    var i = model_index(model, key)
    var exists = i < len(model) and model[i] == key
    if op == 0:
        assert_equal(tree.insert(key), not exists)
        if not exists:
            model.insert(i, key)
    elif op == 1:
        assert_equal(tree.remove(key), exists)
        if exists:
            _ = model.pop(i)
    else:
        assert_equal(key in tree, exists)
    check(tree, model)


def exercise[t: Int]() raises:
    var tree = BTree[Int, t]()
    var model = List[Int]()
    check(tree, model)
    for direction in range(2):
        for key in range(192):
            operation(tree, model, 0, key if direction == 0 else 191 - key)
        for key in range(192):
            operation(tree, model, 0, key)
            operation(tree, model, 1, key + 1000)
        var copied = tree.copy()
        check(copied, model)
        var moved = copied^
        check(moved, model)
        moved.clear()
        moved.clear()
        check(tree, model)
        for key in range(192):
            operation(tree, model, 1, key if direction == 0 else 191 - key)
    var state: UInt64 = 20260930
    for _ in range(12000):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = Int((state >> 32) % 384) - 192
        var op = Int((state >> 16) % 5)
        operation(tree, model, 0 if op < 2 else (1 if op < 4 else 2), key)
    while len(model):
        var key = model[len(model) // 2]
        operation(tree, model, 1, key)
    operation(tree, model, 0, 42)
    operation(tree, model, 1, 42)


@fieldwise_init
struct Record(Comparable, Copyable, Movable):
    var priority: Int
    var payload: String

    def __lt__(self, other: Self) -> Bool:
        return self.priority < other.priority

    def __eq__(self, other: Self) -> Bool:
        return self.priority == other.priority and self.payload == other.payload


def owned() raises:
    var tree = BTree[Record, 2]()
    for i in range(100):
        assert_true(
            tree.insert(
                Record(
                    i,
                    "heap-owned payload beyond inline string capacity: "
                    + String(i),
                )
            )
        )
    for i in range(100):
        assert_false(tree.insert(Record(i, "duplicate")))
    audit(tree)
    var copied = tree.copy()
    var moved = tree^
    var values = moved.to_list()
    values[0].payload = "changed"
    assert_equal(
        moved.minimum().payload,
        "heap-owned payload beyond inline string capacity: 0",
    )
    for i in range(100):
        assert_true(moved.remove(Record((i * 37) % 100, "query")))
        audit(moved)
    assert_equal(len(copied), 100)
    var original = copied.to_list()
    for i in range(100):
        assert_equal(
            original[i].payload,
            "heap-owned payload beyond inline string capacity: " + String(i),
        )
    copied.clear()
    assert_true(copied.insert(Record(1, "reused")))
    var strings = BTree[String, 3]()
    for key in ["gamma", "alpha", "beta", "delta", "epsilon", "zeta", "eta"]:
        _ = strings.insert(key)
    audit(strings)
    assert_equal(strings.minimum(), "alpha")
    assert_true(strings.remove("delta"))
    audit(strings)


def exhaustive() raises:
    # Every insertion permutation and deletion permutation of five keys.
    var orders = List[List[Int]]()
    for a in range(5):
        for b in range(5):
            for c in range(5):
                for d in range(5):
                    for e in range(5):
                        if (
                            a != b
                            and a != c
                            and a != d
                            and a != e
                            and b != c
                            and b != d
                            and b != e
                            and c != d
                            and c != e
                            and d != e
                        ):
                            var order: List[Int] = [a, b, c, d, e]
                            orders.append(order^)
    assert_equal(len(orders), 120)
    for insertion in orders:
        var original = BTree[Int, 2]()
        for key in insertion:
            _ = original.insert(key)
            audit(original)
        for deletion in orders:
            var tree = original.copy()
            var model: List[Int] = [0, 1, 2, 3, 4]
            for key in deletion:
                operation(tree, model, 1, key)


def boundaries() raises:
    var tree = BTree[Int, 2]()
    var empty = tree.copy()
    audit(empty)
    var model = List[Int]()
    for key in [Int.min, Int.max, 0, -1, 1]:
        operation(tree, model, 0, key)
    var destination = BTree[Int, 2]()
    _ = destination.insert(55)
    destination = tree^
    check(destination, model)
    var copy = destination.copy()
    _ = copy.remove(0)
    check(destination, model)
    for key in [Int.max, Int.min, 1, -1, 0]:
        operation(destination, model, 1, key)


@fieldwise_init
struct Counted(Comparable, Copyable, Movable):
    var rank: Int
    var comparisons: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


def comparison_bound[t: Int]() raises:
    # A linear scan would need about t comparisons in a single wide node.
    var comparisons = ArcPointer(0)
    var tree = BTree[Counted, t]()
    for i in range(2000):
        _ = tree.insert(Counted((i * 7919 % 2000) * 2, comparisons))
    for rank in range(-1, 4001):
        comparisons[] = 0
        var found = Counted(rank, comparisons) in tree
        assert_equal(found, 0 <= rank < 4000 and rank % 2 == 0)
        # Twice log2(2000) plus the equality probe of every level.
        assert_true(comparisons[] <= 34)


def textbook_names[t: Int]() raises:
    var tree = BTree[Int, t]()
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
    textbook_names[2]()
    textbook_names[3]()
    textbook_names[32]()
    comparison_bound[2]()
    comparison_bound[16]()
    comparison_bound[1024]()
    exercise[2]()
    exercise[3]()
    exercise[4]()
    exercise[8]()
    exercise[32]()
    boundaries()
    owned()
    exhaustive()
    print("B-tree validation passed")
