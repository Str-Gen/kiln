"""Exercise both directions against Dict and a flat one-copy relation."""

from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import BiMap, BiMapInsert
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Pair(ImplicitlyCopyable):
    var left: Int
    var right: Int


def collision(key: Int) -> UInt64:
    return 17


def search(rows: List[Pair], key: Int, left: Bool) -> Int:
    for i in range(len(rows)):
        if (rows[i].left if left else rows[i].right) == key:
            return i
    return -1


def exercise[
    hl: def(Int) thin -> UInt64,
    hr: def(Int) thin -> UInt64,
]() raises:
    var pairs = BiMap[Int, Int, hl, hr]()
    var forward = Dict[Int, Int]()
    var reverse = Dict[Int, Int]()
    var rows = List[Pair]()
    var state = UInt64(20261221)
    for step in range(3200):
        state = state * 6364136223846793005 + 1442695040888963407
        var left = Int(state % 97)
        var right = Int((state >> 8) % 97)
        var op = Int((state >> 16) % 9)
        var new = Int((state >> 32) % 97)
        if step < 97:
            op = 0
            left = step
            right = 96 - step
        if step >= 3000:
            op = 6
            left = step % 97
        var li = search(rows, left, True)
        var ri = search(rows, right, False)
        if step == 1400:
            pairs.clear()
            pairs.clear()
            rows.clear()
            forward.clear()
            reverse.clear()
        elif op < 4:
            var expected: BiMapInsert
            if left in forward and right in reverse:
                expected = (
                    BiMapInsert.same_pair if forward[left]
                    == right else BiMapInsert.cross_conflict
                )
            elif left in forward:
                expected = BiMapInsert.left_conflict
            elif right in reverse:
                expected = BiMapInsert.right_conflict
            else:
                forward[left] = right
                reverse[right] = left
                expected = BiMapInsert.inserted
            assert_equal(pairs.insert(left, right), expected)
            if li < 0 and ri < 0:
                rows.append(Pair(left, right))
        elif op == 4:
            var ok = left in forward and (left == new or new not in forward)
            assert_equal(pairs.replace_left(left, new), ok)
            if ok:
                var partner = forward.pop(left)
                forward[new] = partner
                reverse[partner] = new
            if li >= 0 and (left == new or search(rows, new, True) < 0):
                rows[li].left = new
        elif op == 5:
            var ok = right in reverse and (right == new or new not in reverse)
            assert_equal(pairs.replace_right(right, new), ok)
            if ok:
                var partner = reverse.pop(right)
                reverse[new] = partner
                forward[partner] = new
            if ri >= 0 and (right == new or search(rows, new, False) < 0):
                rows[ri].right = new
        elif op == 6:
            assert_equal(pairs.remove_left(left), left in forward)
            if left in forward:
                _ = reverse.pop(forward.pop(left))
            if li >= 0:
                _ = rows.pop(li)
        elif op == 7:
            assert_equal(pairs.remove_right(right), right in reverse)
            if right in reverse:
                _ = forward.pop(reverse.pop(right))
            if ri >= 0:
                _ = rows.pop(ri)
        else:
            assert_equal(pairs.contains_left(left), left in forward)
            assert_equal(pairs.contains_right(right), right in reverse)
        assert_equal(len(pairs), len(rows))
        assert_equal(len(pairs), len(forward))
        assert_equal(len(pairs), len(reverse))
        assert_equal(pairs.contains_left(left), search(rows, left, True) >= 0)
        assert_equal(
            pairs.contains_right(right), search(rows, right, False) >= 0
        )
        # Reconstruct both lookup results directly from independent rows.
        for pair in rows:
            assert_true(pairs.contains_left(pair.left))
            assert_true(pairs.contains_right(pair.right))
            assert_equal(pairs.right_for(pair.left), forward[pair.left])
            assert_equal(pairs.left_for(pair.right), reverse[pair.right])
            assert_equal(pairs.right_for(pair.left), pair.right)
            assert_equal(pairs.left_for(pair.right), pair.left)
    assert_equal(len(pairs), 0)
    assert_equal(pairs.insert(5, 5), BiMapInsert.inserted)
    assert_equal(pairs.right_for(5), 5)
    assert_equal(pairs.left_for(5), 5)


def test_mixed_operations_against_three_models() raises:
    comptime M = BiMap[Int, Int]
    exercise[M.hash_left, M.hash_right]()
    exercise[collision, M.hash_right]()
    exercise[M.hash_left, collision]()
    exercise[collision, collision]()


def test_explicit_outcomes_and_owned_keys() raises:
    var b = BiMap[String, Int]()
    with assert_raises():
        _ = b.left_for(42)
    with assert_raises():
        _ = b.right_for("x")
    assert_false(b.replace_right(1, 2))
    assert_false(b.replace_left("a", "b"))
    assert_equal(b.insert("a", 1), BiMapInsert.inserted)
    assert_equal(b.insert("b", 2), BiMapInsert.inserted)
    assert_equal(b.insert("a", 1), BiMapInsert.same_pair)
    assert_equal(b.insert("a", 3), BiMapInsert.left_conflict)
    assert_equal(b.insert("c", 1), BiMapInsert.right_conflict)
    assert_equal(b.insert("a", 2), BiMapInsert.cross_conflict)
    assert_false(b.replace_left("a", "b"))
    assert_false(b.replace_right(2, 1))
    assert_equal(b.left_for(1), "a")
    assert_equal(b.right_for("b"), 2)
    var copy = b.copy()
    assert_true(copy.replace_left("a", "new name"))
    assert_true(copy.replace_right(1, 42))
    assert_equal(copy.left_for(42), "new name")
    assert_true(copy.remove_left("b"))
    assert_false(copy.contains_right(2))
    assert_true(copy.remove_right(42))
    assert_equal(len(copy), 0)
    assert_equal(b.right_for("a"), 1)
    assert_equal(b.left_for(2), "b")
    var both = BiMap[String, String]()
    _ = both.insert("one", "two")
    _ = both.insert("two", "three")
    assert_equal(both.left_for("two"), "one")
    assert_equal(both.right_for("two"), "three")


def by_tens(key: Int) -> UInt64:
    return UInt64(key // 10)


def same_tens(a: Int, b: Int) -> Bool:
    return a // 10 == b // 10


def same_units(a: Int, b: Int) -> Bool:
    return a % 10 == b % 10


def test_independent_equivalence_classes() raises:
    var b = BiMap[Int, Int, by_tens, collision, same_tens, same_units]()
    assert_equal(b.insert(10, 11), BiMapInsert.inserted)
    assert_equal(b.insert(20, 22), BiMapInsert.inserted)
    assert_equal(b.insert(13, 91), BiMapInsert.same_pair)
    assert_equal(b.insert(12, 82), BiMapInsert.cross_conflict)
    assert_equal(b.left_for(101), 10)
    assert_equal(b.right_for(19), 11)
    assert_true(b.replace_left(18, 16))
    assert_equal(b.left_for(1), 16)
    assert_true(b.replace_right(72, 52))
    assert_equal(b.right_for(27), 52)
    assert_false(b.replace_right(1, 92))
    assert_false(b.replace_left(28, 15))
    assert_true(b.remove_right(41))
    assert_false(b.contains_left(12))
    assert_equal(b.right_for(20), 52)


@fieldwise_init
struct Key(Movable):
    var id: Int
    var probe: Optional[LifetimeProbe]


def key_hash(key: Key) -> UInt64:
    return UInt64(key.id)


def key_eq(a: Key, b: Key) -> Bool:
    return a.id == b.id


def owned(
    id: Int, stamp: Int, drops: ArcPointer[List[Int]], moves: ArcPointer[Int]
) -> Key:
    return Key(id, LifetimeProbe(stamp, drops, moves))


def test_move_only_pair_lifetimes_and_reuse() raises:
    var drops = ArcPointer(List[Int](length=266, fill=0))
    var moves = ArcPointer(0)
    var b = BiMap[Key, Key, key_hash, key_hash, key_eq, key_eq]()
    for i in range(130):
        _ = b.insert(
            owned(i, 2 * i, drops, moves),
            owned(200 + i, 2 * i + 1, drops, moves),
        )
    assert_equal(drops[], List[Int](length=266, fill=0))
    var before = moves[]
    assert_equal(b.right_for(Key(4, None)).id, 204)
    assert_equal(b.left_for(Key(208, None)).id, 8)
    assert_equal(before, moves[])
    assert_equal(
        b.insert(owned(4, 260, drops, moves), owned(208, 261, drops, moves)),
        BiMapInsert.cross_conflict,
    )
    assert_false(b.replace_left(Key(3, None), owned(4, 262, drops, moves)))
    assert_true(b.replace_right(Key(208, None), owned(900, 263, drops, moves)))
    assert_equal(b.right_for(Key(8, None)).id, 900)
    assert_equal(b.left_for(Key(204, None)).id, 4)
    for i in range(266):
        assert_equal(drops[][i], Int(i == 17 or (260 <= i and i <= 262)))
    assert_true(b.remove_left(Key(0, None)))
    assert_equal(drops[][0], 1)
    assert_equal(drops[][1], 1)
    assert_true(b.remove_right(Key(329, None)))
    assert_equal(b.right_for(Key(128, None)).id, 328)
    var moved = b^
    moved.clear()
    _ = moved.insert(owned(1, 264, drops, moves), owned(1, 265, drops, moves))
    _ = moved^
    assert_equal(drops[], List[Int](length=266, fill=1))


@fieldwise_init
struct Metered(Movable):
    var id: Int
    var counts: ArcPointer[List[Int]]


def constant(k: Metered) -> UInt64:
    k.counts[][0] += 1
    return 0


def dispersed(k: Metered) -> UInt64:
    k.counts[][0] += 1
    return UInt64(k.id)


def same(a: Metered, b: Metered) -> Bool:
    a.counts[][1] += 1
    return a.id == b.id


def test_chain_lengths_and_geometric_growth() raises:
    var left = ArcPointer(List[Int](length=2, fill=0))
    var right = ArcPointer(List[Int](length=2, fill=0))
    var b = BiMap[Metered, Metered, constant, dispersed, same, same]()
    for i in range(1024):
        _ = b.insert(Metered(i, left), Metered(i, right))
    # Rebuilding appends at chain heads, even under constant hashes.
    assert_true(left[][0] <= 2 * len(b))
    assert_true(right[][0] <= 2 * len(b))
    assert_equal(left[][1], 1024 * 1023 // 2)
    left[] = [0, 0]
    right[] = [0, 0]
    assert_false(b.contains_left(Metered(1024, left)))
    assert_equal(left[], [1, 1024])
    assert_equal(right[], [0, 0])
    assert_equal(b.left_for(Metered(17, right)).id, 17)
    assert_equal(right[], [1, 1])
    assert_equal(left[], [1, 1024])
    right[] = [0, 0]
    assert_true(b.replace_right(Metered(17, right), Metered(17, right)))
    assert_equal(right[][0], 2)
    for i in range(1024):
        assert_true(b.remove_right(Metered(i, right)))
    assert_true(b._pairs.capacity() <= 8)
    assert_equal(len(b._left.heads), b._pairs.capacity())
    assert_equal(len(b._right.heads), b._pairs.capacity())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
