"""Deterministic workloads using independently modeled synthetic owned items."""
from std.testing import assert_equal, assert_true, assert_false, assert_raises
from datastructures import BTree
from test_b_tree import audit


@fieldwise_init
struct Item(Comparable, Copyable, Movable):
    var rank: Int
    var serial: Int
    var payload: List[String]

    def __lt__(self, other: Self) -> Bool:
        # Deliberately reverse numeric order and group three distinct ranks.
        return self.rank // 3 > other.rank // 3

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.serial == other.serial


def label(serial: Int) -> String:
    return (
        "synthetic owned payload that exceeds inline string storage: "
        + String(serial)
    )


def item(rank: Int, serial: Int) -> Item:
    var payload: List[String] = [
        label(serial),
        "second separately owned string payload for lifecycle checks",
    ]
    return Item(rank, serial, payload^)


def matches(value: Item, rank: Int, serial: Int) raises:
    assert_equal(value.rank, rank)
    assert_equal(value.serial, serial)
    assert_equal(len(value.payload), 2)
    assert_equal(value.payload[0], label(serial))
    assert_equal(
        value.payload[1],
        "second separately owned string payload for lifecycle checks",
    )


def check[
    t: Int
](tree: BTree[Item, t], ranks: List[Int], serials: List[Int]) raises:
    audit(tree)
    var count = 0
    var values = tree.to_list()
    # Independent finite-domain model, no sorting or tree comparator used.
    for offset in range(64):
        var bucket = 63 - offset
        var query = item(3 * bucket + 2, -99)
        assert_equal(query in tree, serials[bucket] >= 0)
        if serials[bucket] >= 0:
            assert_true(count < len(values))
            matches(values[count], ranks[bucket], serials[bucket])
            count += 1
    assert_equal(len(tree), count)
    assert_equal(len(values), count)
    if count:
        var least = tree.minimum()
        var greatest = tree.maximum()
        matches(least, values[0].rank, values[0].serial)
        matches(greatest, values[count - 1].rank, values[count - 1].serial)
        # Both extrema and traversal must deep-copy nested List/String payloads.
        least.payload[0] = "mutated returned minimum"
        greatest.payload.clear()
        values[0].payload[1] = "mutated returned traversal"
        var unchanged = tree.minimum()
        matches(unchanged, unchanged.rank, unchanged.serial)
        var last = tree.maximum()
        matches(last, last.rank, last.serial)
    else:
        with assert_raises():
            _ = tree.minimum()
        with assert_raises():
            _ = tree.maximum()


def run[t: Int](seed: UInt64) raises:
    var tree = BTree[Item, t]()
    var ranks = List[Int](length=64, fill=-1)
    var serials = List[Int](length=64, fill=-1)
    var state = seed
    for step in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        var rank = Int((state >> 32) % 192)
        var bucket = rank // 3
        var op = Int((state >> 16) % 10)
        var query = item(rank, step)
        if op < 4:
            var present = serials[bucket] >= 0
            assert_equal(tree.insert(query^), not present)
            if not present:
                ranks[bucket] = rank
                serials[bucket] = step
        elif op < 6:
            assert_equal(tree.remove(query), serials[bucket] >= 0)
            serials[bucket] = -1
        elif op == 6:
            assert_equal(query in tree, serials[bucket] >= 0)
        elif op == 7:
            var cloned = tree.copy()
            check(cloned, ranks, serials)
            # Mutation of a copy must leave the original representative intact.
            _ = cloned.remove(query)
            _ = cloned.insert(item(rank, -7))
            cloned.clear()
            assert_true(cloned.insert(item(999, -8)))
        elif op == 8:
            # Replace a nonempty destination, then reinitialize the consumed
            # source by transferring it back.
            var destination = BTree[Item, t]()
            _ = destination.insert(item(999, -9))
            destination = tree^
            tree = destination^
        elif step % 137 == 0:
            tree.clear()
            tree.clear()
            for i in range(64):
                serials[i] = -1
        check(tree, ranks, serials)
    # Drain with ordering-equivalent queries whose payload/rank need not match.
    for bucket in range(64):
        assert_equal(tree.remove(item(bucket * 3, -1)), serials[bucket] >= 0)
        serials[bucket] = -1
        check(tree, ranks, serials)
    assert_true(tree.insert(item(0, 3000)))
    tree.clear()
    check(tree, ranks, serials)


def stable_noops() raises:
    var tree = BTree[Item, 2]()
    for rank in range(192):
        _ = tree.insert(item(rank, rank))
    var root = tree._root
    assert_false(tree.insert(item(1, -1)))
    assert_false(tree.remove(item(999, -1)))
    assert_true(tree._root == root)
    audit(tree)
    var snapshot = tree.to_list()
    # The first rank inserted in each equivalence class survives duplicates.
    for i in range(64):
        matches(snapshot[i], (63 - i) * 3, (63 - i) * 3)
    var copy = tree.copy()
    tree = copy.copy()
    audit(tree)
    copy.clear()
    assert_equal(len(tree), 64)
    # Results remain owned after the originating tree has been destroyed.
    tree.clear()
    matches(snapshot[0], 189, 189)


def main() raises:
    for seed in [UInt64(1), UInt64(42), UInt64(20260930), UInt64(987654321)]:
        run[2](seed)
        run[5](seed)
        run[17](seed)
    stable_noops()
    print(
        "Synthetic items passed: 24,000 mixed operations; degrees 2, 5, 17;"
        " four seeds"
    )
