from std.testing import assert_equal, assert_raises, TestSuite
from datastructures import SegmentTree, Monoid, IntSum, IntMin, IntMax


# Deliberately independent O(n) array scans, with no tree indexing.
def check_numeric[
    M: Monoid
](tree: SegmentTree[M], values: List[Int],) raises where M.Value == Int:
    assert_equal(len(tree), len(values))
    for i in range(len(values)):
        assert_equal(rebind[Int](tree.get(i)), values[i])
    for start in range(len(values) + 1):
        var total = 0
        var smallest = IntMin.identity()
        var largest = IntMax.identity()
        for end in range(start, len(values) + 1):
            comptime if M == IntSum:
                assert_equal(rebind[Int](tree.query(start, end)), total)
            elif M == IntMin:
                assert_equal(rebind[Int](tree.query(start, end)), smallest)
            else:
                assert_equal(rebind[Int](tree.query(start, end)), largest)
            if end < len(values):
                comptime if M == IntSum:
                    total += values[end]
                smallest = min(smallest, values[end])
                largest = max(largest, values[end])
    assert_equal(
        rebind[Int](tree.aggregate_all()),
        rebind[Int](tree.query(0, len(values))),
    )


def numeric_trace[M: Monoid]() raises where M.Value == Int:
    var sizes: List[Int] = [
        0,
        1,
        2,
        3,
        4,
        5,
        7,
        8,
        9,
        15,
        16,
        17,
        31,
        32,
        33,
        63,
        64,
        65,
    ]
    var state = UInt64(20260930)
    for n in sizes:
        var values = List[Int]()
        for i in range(n):
            values.append((i * 19) % 41 - 20)
        var tree = SegmentTree[M](rebind[List[M.Value]](values))
        check_numeric[M](tree, values)
        for step in range(32):
            if n == 0:
                break
            state = state * 1664525 + 1013904223
            var index = Int(state % UInt64(n))
            if step % 4 == 0:
                index = 0
            elif step % 4 == 1:
                index = n - 1
            var value = Int((state >> 32) % 81) - 40
            tree.set(index, rebind[M.Value](value))
            values[index] = value
            check_numeric[M](tree, values)
        var copy = tree.copy()
        tree.reset(rebind[M.Value](Int(7)))
        check_numeric[M](copy, values)
        for i in range(n):
            values[i] = 7
        check_numeric[M](tree, values)
        tree.reset()
        for i in range(n):
            values[i] = rebind[Int](M.identity())
        check_numeric[M](tree, values)


def test_sum() raises:
    numeric_trace[IntSum]()


def test_minimum() raises:
    numeric_trace[IntMin]()


def test_maximum() raises:
    numeric_trace[IntMax]()


def test_invalid_and_empty() raises:
    var empty = SegmentTree[IntSum]()
    assert_equal(len(empty), 0)
    assert_equal(empty.aggregate_all(), 0)
    assert_equal(empty.query(0, 0), 0)
    empty.reset(9)
    empty.reset()
    with assert_raises():
        _ = empty.get(0)
    with assert_raises():
        empty.set(0, 3)
    with assert_raises():
        _ = empty.query(0, 1)
    var values: List[Int] = [2, 3, 5]
    var tree = SegmentTree[IntSum](values)
    for index in [-1, 3, 100]:
        with assert_raises():
            tree.set(index, 9)
        with assert_raises():
            _ = tree.get(index)
    with assert_raises():
        _ = tree.query(-1, 0)
    with assert_raises():
        _ = tree.query(2, 1)
    with assert_raises():
        _ = tree.query(0, 4)
    with assert_raises():
        _ = tree.query(4, 4)
    with assert_raises():
        _ = tree.query(0, -1)
    check_numeric[IntSum](tree, values)
    values[0] = 100
    assert_equal(tree.get(0), 2)


struct Concatenate(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        return left + right


def check_strings(tree: SegmentTree[Concatenate], values: List[String]) raises:
    for start in range(len(values) + 1):
        var expected = String()
        for end in range(start, len(values) + 1):
            assert_equal(tree.query(start, end), expected)
            if end < len(values):
                expected += values[end]
    assert_equal(tree.aggregate_all(), tree.query(0, len(values)))


def test_noncommutative_owned_strings() raises:
    for n in range(18):
        var values = List[String]()
        for i in range(n):
            values.append(String(i) + "|")
        var tree = SegmentTree[Concatenate](values)
        check_strings(tree, values)
        var copy = tree.copy()
        for i in range(n):
            tree.set(i, "updated")
            values[i] = "updated"
            check_strings(tree, values)
        if n:
            assert_equal(copy.get(0), "0|")
            var result = tree.get(0)
            result += "changed"
            assert_equal(tree.get(0), "updated")
            var total = tree.aggregate_all()
            total += "changed"
            assert_equal(tree.aggregate_all(), tree.query(0, n))
        tree.reset("x")
        for i in range(n):
            values[i] = "x"
        check_strings(tree, values)
        tree.reset()
        assert_equal(tree.aggregate_all(), "")


@fieldwise_init
struct Affine(Copyable, Movable):
    var a: Int
    var b: Int


struct Compose(Monoid):
    """Apply left transform, then right transform, modulo 97."""

    comptime Value = Affine

    @staticmethod
    def identity() -> Affine:
        return Affine(1, 0)

    @staticmethod
    def combine(left: Affine, right: Affine) -> Affine:
        return Affine(
            (right.a * left.a) % 97, (right.a * left.b + right.b) % 97
        )


def check_affine(tree: SegmentTree[Compose], values: List[Affine]) raises:
    for start in range(len(values) + 1):
        for end in range(start, len(values) + 1):
            var result = tree.query(start, end)
            # Independent model applies each function directly to several inputs.
            for x in [0, 1, 13, 96]:
                var expected = x
                for i in range(start, end):
                    expected = (values[i].a * expected + values[i].b) % 97
                assert_equal((result.a * x + result.b) % 97, expected)
    var total = tree.aggregate_all()
    var queried = tree.query(0, len(values))
    assert_equal(total.a, queried.a)
    assert_equal(total.b, queried.b)


def test_custom_noncommutative_value() raises:
    var values = List[Affine]()
    for i in range(19):
        values.append(Affine(i % 5, (i * 13) % 97))
    var tree = SegmentTree[Compose](values)
    check_affine(tree, values)
    var copy = tree.copy()
    for i in range(len(values)):
        var next = Affine(3, i)
        tree.set(i, next)
        values[i] = next^
        check_affine(tree, values)
    assert_equal(copy.get(0).a, 0)
    var result = tree.get(0)
    result.a = 90
    assert_equal(tree.get(0).a, 3)
    tree.reset(Affine(2, 1))
    for i in range(len(values)):
        values[i] = Affine(2, 1)
    check_affine(tree, values)
    tree.reset()
    for i in range(len(values)):
        values[i] = Compose.identity()
    check_affine(tree, values)


def test_policy_laws_and_numeric_limits() raises:
    for a in [-7, 0, 11]:
        for b in [-7, 0, 11]:
            for c in [-7, 0, 11]:
                assert_equal(
                    IntSum.combine(IntSum.combine(a, b), c),
                    IntSum.combine(a, IntSum.combine(b, c)),
                )
                assert_equal(
                    IntMin.combine(IntMin.combine(a, b), c),
                    IntMin.combine(a, IntMin.combine(b, c)),
                )
                assert_equal(
                    IntMax.combine(IntMax.combine(a, b), c),
                    IntMax.combine(a, IntMax.combine(b, c)),
                )
        assert_equal(IntSum.combine(a, IntSum.identity()), a)
        assert_equal(IntSum.combine(IntSum.identity(), a), a)
        assert_equal(IntMin.combine(a, IntMin.identity()), a)
        assert_equal(IntMin.combine(IntMin.identity(), a), a)
        assert_equal(IntMax.combine(a, IntMax.identity()), a)
        assert_equal(IntMax.combine(IntMax.identity(), a), a)
    var values: List[Int] = [IntMin.identity(), 0, IntMax.identity()]
    var smallest = SegmentTree[IntMin](values)
    var largest = SegmentTree[IntMax](values)
    check_numeric[IntMin](smallest, values)
    check_numeric[IntMax](largest, values)


def test_borrowed_slice_and_leaf_refs() raises:
    var values: List[String] = ["skip", "a", "bb", "skip"]
    var tree = SegmentTree[Concatenate](values[1:3])
    values[1] = "changed"
    ref leaf = tree.get_ref(1)
    ref aggregate = tree.aggregate_all_ref()
    assert_equal(leaf, "bb")
    assert_equal(aggregate, "abb")
    tree.set(1, String("c"))
    assert_equal(tree.aggregate_all_ref(), "ac")
    with assert_raises():
        _ = tree.get_ref(2)
    var empty = SegmentTree[Concatenate](values[1:1])
    assert_equal(empty.aggregate_all_ref(), "")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
