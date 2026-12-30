from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import MergeSortTree


def _check(values: List[Int]) raises:
    var t = MergeSortTree[Int](values)
    var n = len(values)
    assert_equal(len(t), n)
    for l in range(n + 1):
        for r in range(l, n + 1):
            var sorted = List[Int]()
            sorted.extend(values[l:r])
            sort(sorted)
            for low in range(-2, 3):
                var repeats = 0
                for i in range(l, r):
                    repeats += Int(values[i] == low)
                assert_equal(t.count_equal(l, r, low), repeats)

                def compare(x: Int) {imm low} -> Int:
                    return x - low

                var found = Span(sorted).binary_search_by(compare)
                assert_equal(Bool(found), repeats > 0)
                for high in range(low, 3):
                    var model = 0
                    for i in range(l, r):
                        model += Int(low <= values[i] < high)
                    assert_equal(t.count(l, r, low, high), model)


def test_all_value_and_position_intervals() raises:
    var limit = 1
    for n in range(7):
        for code in range(limit):
            var x = code
            var values = List[Int]()
            for _ in range(n):
                values.append(x % 3 - 1)
                x //= 3
            _check(values)
        limit *= 3


def test_extrema_and_bounds() raises:
    var values: List[Int] = [Int.max, 0, Int.min, Int.max, Int.min]
    var tree = MergeSortTree[Int](values)
    assert_equal(tree.count(0, 5, Int.min, Int.max), 3)
    assert_equal(tree.count_equal(0, 5, Int.max), 2)
    assert_equal(tree.count_equal(1, 5, Int.min), 2)
    for x in [Int.min, -1, 6, Int.max]:
        with assert_raises():
            _ = tree.count(x, x, 0, 1)
        with assert_raises():
            _ = tree.count_equal(0, x, 0)
    with assert_raises():
        _ = tree.count_equal(3, 2, 1)
    with assert_raises():
        _ = tree.count(0, 0, 4, 3)


@fieldwise_init
struct _Key(Comparable, Copyable, Movable):
    var rank: Int
    var tag: String
    var copies: ArcPointer[Int]
    var comparisons: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.rank = copy.rank
        self.tag = copy.tag.copy()
        self.copies = copy.copies
        self.comparisons = copy.comparisons
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        self.comparisons[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.tag == other.tag


def test_order_equivalence_no_query_copies() raises:
    var copies = ArcPointer(0)
    var comparisons = ArcPointer(0)
    var n = 4099
    var values = List[_Key](capacity=65537)
    for i in range(n):
        values.append(_Key(i % 7, String(i), copies, comparisons))
    copies[] = 0
    var t = MergeSortTree[_Key](values[1 : n - 1])
    assert_true(n - 2 <= copies[] <= 14 * (n - 2))
    var copy = t.copy()
    values.clear()
    var low = _Key(1, "absent", copies, comparisons)
    var high = _Key(4, "other", copies, comparisons)
    var eq = 0
    var inside = 0
    for i in range(1, n - 3):
        eq += Int((i + 1) % 7 == 1)
        inside += Int(1 <= (i + 1) % 7 < 4)
    copies[] = 0
    comparisons[] = 0
    assert_equal(copy.count_equal(1, n - 3, low), eq)
    assert_equal(t.count(1, n - 3, low, high), inside)
    assert_equal(copies[], 0)
    # Two searches of 13 steps per query, plus the check of high and low.
    assert_true(comparisons[] <= 4 * 13 + 1)


def test_uneven_levels_and_duplicate_runs() raises:
    var n = 65537
    var values = List[Int](length=n, fill=8)
    values[0] = -1
    values[n - 1] = 9
    var t = MergeSortTree[Int](values)
    values.clear()
    for i in range(18):
        var l = min(n - 1, 1 << i)
        assert_equal(t.count_equal(l, n, 8), n - l - 1)
        assert_equal(t.count(0, l, -1, 9), l)
    assert_equal(t.count(0, n, 7, 10), n - 1)


def test_word_and_block_boundaries() raises:
    var state = UInt64(6907)
    for n in [1, 2, 63, 64, 65, 127, 128, 129, 511, 512, 513, 1024, 1500]:
        var values = List[Int](capacity=n)
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            values.append(Int((state >> 32) % 41) - 20)
        var tree = MergeSortTree[Int](values)
        for step in range(300):
            state = state * 6364136223846793005 + 1442695040888963407
            var start = Int((state >> 8) % UInt64(n + 1))
            var end = Int((state >> 24) % UInt64(n + 1))
            if end < start:
                swap(start, end)
            if step % 5 == 0:
                end = n
            var low = Int((state >> 40) % 45) - 22
            var high = low + Int((state >> 50) % 20)
            var inside = 0
            var equal = 0
            for i in range(start, end):
                inside += Int(low <= values[i] < high)
                equal += Int(values[i] == low)
            assert_equal(tree.count(start, end, low, high), inside)
            assert_equal(tree.count_equal(start, end, low), equal)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
