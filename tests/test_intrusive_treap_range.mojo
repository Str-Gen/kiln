"""Compare both bounds and equivalent slot IDs with independent linear scans."""

from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)

from datastructures import (
    HookError,
    TreapNode,
    IntrusiveTreap,
    IntSum,
    inclusive_scan,
)
from intrusive_treap_model import check_treap


def _check(keys: List[Int], permutation: List[Int]) raises:
    var priorities = List[Int](
        length=len(keys), fill_with=lambda i: (i * 13) % 5
    )
    var rows = List[TreapNode[Int, Int, Int]]()
    for i in range(len(keys)):
        rows.append(TreapNode(keys[i], priorities[i], i))
    var tree = IntrusiveTreap(Span(rows))
    var sorted_slots = List[Int]()
    for length in range(len(keys) + 1):
        if length:
            var i = permutation[length - 1]
            tree.insert(i)
            var p = 0
            while p < len(sorted_slots) and keys[sorted_slots[p]] <= keys[i]:
                p += 1
            sorted_slots.insert(p, i)
        for rank in [Int.min, -1, length, Int.max]:
            assert_false(tree.nth(rank))
        var forward = tree.first()
        var reverse = tree.last()
        for rank in range(length):
            assert_equal(tree.nth(rank).value(), sorted_slots[rank])
            assert_equal(tree.rank(sorted_slots[rank]), rank)
            assert_equal(forward.value(), sorted_slots[rank])
            assert_equal(reverse.value(), sorted_slots[length - rank - 1])
            forward = tree.after(forward.value())
            reverse = tree.before(reverse.value())
        assert_false(forward)
        assert_false(reverse)
        for key in [Int.min, -1, 0, 1, 2, 3, 4, Int.max]:
            var lower = Optional[Int]()
            var upper = Optional[Int]()
            var expected = List[Int]()
            for i in sorted_slots:
                if not lower and keys[i] >= key:
                    lower = i
                if not upper and keys[i] > key:
                    upper = i
                if keys[i] == key:
                    expected.append(i)
            assert_equal(tree.lower_bound(key), lower)
            assert_equal(tree.upper_bound(key), upper)
            assert_equal(tree.count(key), len(expected))
            for end in [-1, 1, 2, Int.max]:
                var wanted = List[Int]()
                for slot in sorted_slots:
                    if key <= keys[slot] < end:
                        wanted.append(slot)
                var actual = List[Int]()
                for slot in tree.between(key, end):
                    actual.append(slot)
                assert_equal(actual, wanted)
            var matches = tree.equal_range(key)
            for _ in range(2):
                var got = List[Int]()
                for slot in matches:
                    got.append(slot)
                assert_equal(got, expected)
    check_treap(tree, keys, priorities, permutation)


def test_all_ternary_keys() raises:
    for n in range(7):
        var order = List[Int](length=n, fill_with=lambda i: n - 1 - i)
        for code in range(3**n):
            var keys = List[Int]()
            var rest = code
            for _ in range(n):
                keys.append(rest % 3)
                rest //= 3
            _check(keys, order)
    _check([Int.max, Int.min, Int.min, Int.max, 2], [4, 2, 1, 3, 0])


def _by_length(a: String, b: String) -> Bool:
    return a.byte_length() < b.byte_length()


def test_comparator_equivalence() raises:
    var rows = [
        TreapNode(String("red"), 4, 0),
        TreapNode(String("blue"), 3, 1),
        TreapNode(String("one"), 2, 2),
        TreapNode(String("six"), 1, 3),
        TreapNode(String("go"), 0, 4),
    ]
    var tree = IntrusiveTreap[String, Int, Int, origin_of(rows[0]), _by_length](
        Span(rows)
    )
    for i in [3, 1, 4, 2, 0]:
        tree.insert(i)
    var matches = tree.equal_range(String("new"))
    var ids = List[Int]()
    for i in matches:
        ids.append(tree.value(i))
    assert_equal(ids, [3, 2, 0])
    assert_equal(tree.count("cat"), 3)
    var between = tree.between("me", "talk")
    assert_equal(inclusive_scan[IntSum](between), [4, 7, 9, 9])
    var cursor = matches.copy()
    assert_equal(inclusive_scan[IntSum](cursor), [3, 5, 5])
    assert_equal(tree.lower_bound("cat").value(), 3)
    assert_equal(tree.upper_bound("cow").value(), 1)


@fieldwise_init
struct _Key(Comparable, Movable):
    var rank: Int
    var calls: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank


def test_move_only_keys_and_no_comparisons_during_walk() raises:
    var count = ArcPointer(0)
    var rows = List[TreapNode[_Key, Int, Int]]()
    for i in range(2047):
        rows.append(TreapNode(_Key(i % 5, count), (i * 37) % 2047, i))
    var tree = IntrusiveTreap(Span(rows))
    for i in range(tree.capacity()):
        count[] = 0
        tree.insert(i)
        assert_true(count[] <= i)
    for k in range(-1, 6):
        count[] = 0
        var matches = tree.equal_range(_Key(k, count))
        var bounds_cost = count[]
        assert_true(bounds_cost <= 2 * len(tree))
        var seen = 0
        for slot in matches:
            assert_equal(slot, k + seen * 5)
            seen += 1
        assert_equal(count[], bounds_cost)
        assert_equal(seen, (2051 - k) // 5 if 0 <= k < 5 else 0)


def _descending(a: Int, b: Int) -> Bool:
    return a > b


def test_reversed_policy_and_rejected_slots() raises:
    var rows = [TreapNode(3, 5, 0), TreapNode(7, 9, 1), TreapNode(4, 3, 2)]
    var tree = IntrusiveTreap[Int, Int, Int, origin_of(rows[0]), _descending](
        Span(rows)
    )
    for i in range(3):
        with assert_raises(error=HookError.wrong_owner):
            _ = tree.rank(i)
        with assert_raises(error=HookError.wrong_owner):
            _ = tree.after(i)
        with assert_raises(error=HookError.wrong_owner):
            _ = tree.before(i)
        tree.insert(i)
    for i in [-1, 3, Int.max]:
        with assert_raises(error=HookError.invalid_index):
            _ = tree.rank(i)
        with assert_raises(error=HookError.invalid_index):
            _ = tree.after(i)
        with assert_raises(error=HookError.invalid_index):
            _ = tree.before(i)
    var got = List[Int]()
    for i in tree.between(7, 3):
        got.append(i)
    assert_equal(got, [1, 2])
    for i in tree.between(3, 7):
        got.append(i)
    assert_equal(got, [1, 2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
