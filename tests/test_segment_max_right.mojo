from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SegmentTree, IntSum, IntMin, IntMax, Monoid


def _check(values: List[Int], tree: SegmentTree[IntSum]) raises:
    var n = len(values)
    for start in range(n + 1):
        for limit in range(1 + 5 * n):
            var end = start
            var total = 0
            while end < n and total + values[end] <= limit:
                total += values[end]
                end += 1
            var hit = tree.max_right(start, lambda x: x <= limit)
            assert_equal(hit, end)
            assert_equal(tree.query(start, hit), total)
            if hit < n:
                assert_true(tree.query(start, hit + 1) > limit)


def test_every_start_and_sum_on_edits() raises:
    var state = UInt64(6501)
    for n in [0, 1, 2, 3, 4, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65]:
        var values = List[Int](length=n, fill=0)
        var tree = SegmentTree[IntSum](values)
        _check(values, tree)
        for t in range(2 * n):
            state = state * 6364136223846793005 + 1442695040888963407
            var i = Int(state >> 32) % n
            values[i] = Int(state % 6)
            tree.set(i, values[i])
            if t == n - 1 or t == 2 * n - 1:
                _check(values, tree)


struct _Cat(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_noncommutative_prefix_and_empty_tokens() raises:
    var values: List[String] = [
        "",
        "a",
        "bcd",
        "π",
        "x",
        "",
        "x",
        "b",
        "a",
        "",
        "z",
    ]
    var tree = SegmentTree[_Cat](values)
    for start in range(len(values) + 1):
        var target = String()
        for end in range(start, len(values) + 1):
            var expected = end
            while expected < len(values) and values[expected] == "":
                expected += 1
            var pattern = target + "!"
            var hit = tree.max_right(start, lambda s: pattern.startswith(s))
            assert_equal(hit, expected)
            assert_equal(tree.query(start, hit), target)
            if end < len(values):
                target += values[end]


def test_extrema_and_rejections() raises:
    var values: List[Int] = [Int.max, 8, 9, Int.min, 0, 17]
    var low = SegmentTree[IntMin](values)
    var high = SegmentTree[IntMax](values)
    for i in range(len(values) + 1):
        var a = i
        while a < len(values) and values[a] >= 7:
            a += 1
        var b = i
        while b < len(values) and values[b] < 9:
            b += 1
        assert_equal(low.max_right(i, lambda x: x >= 7), a)
        assert_equal(high.max_right(i, lambda x: x < 9), b)
    var empty = SegmentTree[IntSum]()
    assert_equal(empty.max_right(0, lambda x: x == 0), 0)
    with assert_raises():
        _ = empty.max_right(0, lambda x: x > 0)
    for i in [0, len(low)]:
        with assert_raises():
            _ = low.max_right(i, lambda x: x != Int.max)
    for i in [Int.min, -1, len(low) + 1, Int.max]:
        with assert_raises():
            _ = low.max_right(i, lambda x: True)
    assert_equal(low.aggregate_all(), Int.min)


def test_logarithmic_predicate_count() raises:
    for height in range(1, 19):
        for n in [(1 << height) - 1, 1 << height, (1 << height) + 1]:
            var tree = SegmentTree[IntSum](List[Int](length=n, fill=1))
            for start in [0, 1, n // 3, n - 1, n]:
                for budget in [0, 1, n // 4, n // 2, n - 1, n]:
                    var calls = 0

                    def fits(x: Int) {mut calls, imm budget} -> Bool:
                        calls += 1
                        return x <= budget

                    assert_equal(
                        tree.max_right(start, fits), min(n, start + budget)
                    )
                    assert_true(1 <= calls <= 2 * (height + 1) + 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
