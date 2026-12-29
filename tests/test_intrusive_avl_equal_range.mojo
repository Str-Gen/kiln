"""Compare both bounds and equivalent slot IDs with independent linear scans."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true

from datastructures import AVLNode, IntrusiveAVL, IntSum, inclusive_scan
from intrusive_avl_model import check_avl


def _check(keys: List[Int], permutation: List[Int]) raises:
    var rows = List[AVLNode[Int, Int]]()
    for i in range(len(keys)):
        rows.append(AVLNode(keys[i], i))
    var tree = IntrusiveAVL(Span(rows))
    var sorted_slots = List[Int]()
    for length in range(len(keys) + 1):
        if length:
            var i = permutation[length - 1]
            tree.insert(i)
            var p = 0
            while p < len(sorted_slots) and keys[sorted_slots[p]] <= keys[i]:
                p += 1
            sorted_slots.insert(p, i)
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
            var matches = tree.equal_range(key)
            for _ in range(2):
                var got = List[Int]()
                for slot in matches:
                    got.append(slot)
                assert_equal(got, expected)
    check_avl(tree, keys, permutation)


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
        AVLNode(String("red"), 0),
        AVLNode(String("blue"), 1),
        AVLNode(String("one"), 2),
        AVLNode(String("six"), 3),
        AVLNode(String("go"), 4),
    ]
    var tree = IntrusiveAVL[String, Int, origin_of(rows[0]), _by_length](
        Span(rows)
    )
    for i in [3, 1, 4, 2, 0]:
        tree.insert(i)
    var matches = tree.equal_range(String("new"))
    var ids = List[Int]()
    for i in matches:
        ids.append(tree.value(i))
    assert_equal(ids, [3, 2, 0])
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


def test_move_only_keys_and_logarithmic_comparisons() raises:
    var count = ArcPointer(0)
    var rows = List[AVLNode[_Key, Int]]()
    for i in range(2047):
        rows.append(AVLNode(_Key(i % 5, count), i))
    var tree = IntrusiveAVL(Span(rows))
    for i in range(tree.capacity()):
        count[] = 0
        var height = tree.height()
        tree.insert(i)
        assert_true(count[] <= height)
    for k in range(-1, 6):
        count[] = 0
        var matches = tree.equal_range(_Key(k, count))
        var bounds_cost = count[]
        assert_true(bounds_cost <= 2 * tree.height())
        var seen = 0
        for slot in matches:
            assert_equal(slot, k + seen * 5)
            seen += 1
        assert_equal(count[], bounds_cost)
        assert_equal(seen, (2051 - k) // 5 if 0 <= k < 5 else 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
