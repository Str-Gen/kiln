from std.testing import assert_equal, assert_raises, assert_true, TestSuite
from datastructures import (
    LazySegmentTree,
    LazyAction,
    IntAffineSum,
    AffineUpdate,
    SparseTable,
    IdempotentMonoid,
    IntMin,
    IntMax,
)


def check_ranges(
    mut tree: LazySegmentTree[IntAffineSum], values: List[Int]
) raises:
    var total = 0
    for value in values:
        total += value
    assert_equal(tree.aggregate_all(), total)
    assert_equal(len(tree), len(values))
    for start in range(len(values) + 1):
        var expected = 0
        for end in range(start, len(values) + 1):
            assert_equal(tree.query(start, end), expected)
            if end < len(values):
                expected += values[end]
    for i in range(len(values)):
        assert_equal(tree.get(i), values[i])


def test_lazy_array_model() raises:
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33]:
        var values = List[Int](length=n, fill=0)
        var tree = LazySegmentTree[IntAffineSum](values)
        var state = UInt64(123)
        for step in range(120):
            state = state * 6364136223846793005 + 1442695040888963407
            var start = Int((state >> 32) % UInt64(n + 1))
            var end = Int((state >> 16) % UInt64(n + 1))
            if start > end:
                swap(start, end)
            if step % 4 == 0:
                start = 0
                end = n
            var multiplier = Int(state % 3) - 1
            var offset = Int((state >> 24) % 11) - 5
            tree.update(start, end, AffineUpdate(multiplier, offset))
            for i in range(start, end):
                values[i] = multiplier * values[i] + offset
            # Leave pending tags across multiple operations before querying.
            if step % 7 == 0:
                check_ranges(tree, values)
        var copy = tree.copy()
        tree.update(0, n, AffineUpdate(0, 99))
        check_ranges(copy, values)
        for i in range(n):
            values[i] = 99
        check_ranges(tree, values)


def test_action_laws_and_order() raises:
    for a in [-1, 0, 1, 2]:
        for b in [-3, 0, 7]:
            var older = AffineUpdate(a, b)
            var identity = IntAffineSum.identity_update()
            for c in [-1, 0, 2]:
                var newer = AffineUpdate(c, 5)
                var composed = IntAffineSum.compose(newer, older)
                for x in [-9, 0, 11]:
                    assert_equal(
                        IntAffineSum.apply(composed, x, 3),
                        IntAffineSum.apply(
                            newer, IntAffineSum.apply(older, x, 3), 3
                        ),
                    )
                    assert_equal(IntAffineSum.apply(identity, x, 3), x)
                    assert_equal(
                        IntAffineSum.apply(older, x + 4, 5),
                        IntAffineSum.apply(older, x, 3)
                        + IntAffineSum.apply(older, 4, 2),
                    )
    var values: List[Int] = [1, 2, 3, 4, 5]
    var tree = LazySegmentTree[IntAffineSum](values)
    tree.update(0, 5, AffineUpdate(0, 7))
    tree.update(0, 5, AffineUpdate(1, 3))
    assert_equal(tree.query(1, 4), 30)
    tree.update(0, 5, AffineUpdate(0, 2))
    assert_equal(tree.query(0, 5), 10)


struct AssignText(LazyAction):
    comptime Value = String
    comptime Update = Optional[String]

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        return left + right

    @staticmethod
    def identity_update() -> Optional[String]:
        return None

    @staticmethod
    def compose(
        newer: Optional[String], older: Optional[String]
    ) -> Optional[String]:
        if newer:
            return newer.copy()
        return older.copy()

    @staticmethod
    def apply(update: Optional[String], value: String, length: Int) -> String:
        if not update:
            return value.copy()
        var result = String()
        for _ in range(length):
            result += update.value()
        return result^


def test_owned_noncommutative_lazy_policy() raises:
    var values: List[String] = ["a", "bb", "c", "d", "e"]
    var tree = LazySegmentTree[AssignText](values)
    tree.update(0, 4, Optional[String]("x"))
    tree.update(1, 3, Optional[String]("yz"))
    var copy = tree.copy()
    tree.update(0, 5, Optional[String]("z"))
    assert_equal(copy.query(0, 5), "xyzyzxe")
    assert_equal(copy.query(2, 5), "yzxe")
    assert_equal(tree.query(0, 5), "zzzzz")
    assert_equal(values[0], "a")
    var output = copy.get(1)
    output += "!"
    assert_equal(copy.get(1), "yz")
    copy.update(0, 5, AssignText.identity_update())
    assert_equal(copy.query(0, 5), "xyzyzxe")


def test_sparse_numeric_models() raises:
    for n in range(70):
        var values = List[Int]()
        for i in range(n):
            values.append((i * 37) % 53 - 26)
        var low = SparseTable[IntMin](values)
        var high = SparseTable[IntMax](values)
        assert_equal(len(low), n)
        for start in range(n + 1):
            var smallest = IntMin.identity()
            var largest = IntMax.identity()
            for end in range(start, n + 1):
                assert_equal(low.query(start, end), smallest)
                assert_equal(high.query(start, end), largest)
                if end < n:
                    smallest = min(smallest, values[end])
                    largest = max(largest, values[end])


struct FirstText(IdempotentMonoid):
    """First nonempty string: associative/idempotent but not commutative."""

    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        if left.byte_length():
            return left.copy()
        return right.copy()


def test_sparse_owned_noncommutative() raises:
    var values: List[String] = ["", "b", "a", "", "c", "d", "e"]
    var table = SparseTable[FirstText](values)
    var copy = table.copy()
    for start in range(len(values) + 1):
        for end in range(start, len(values) + 1):
            var expected = String()
            for i in range(start, end):
                if not expected.byte_length():
                    expected = values[i].copy()
            assert_equal(copy.query(start, end), expected)
    values[1] = "changed"
    var result = table.query(0, 3)
    result += "changed"
    assert_equal(table.query(0, 3), "b")


def test_sparse_storage_ignores_input_reserve() raises:
    # Inspect allocated slots to test the storage contract, not exact layout.
    for n in [0, 1, 7]:
        var values = List[Int](capacity=4096)
        for i in range(n):
            values.append(i)
        var table = SparseTable[IntMin](values)
        var slots = 0
        for row in table._rows:
            slots += row.capacity()
        assert_true(slots <= 8 * (n + 1) * (len(table._rows) + 1))
        assert_equal(values.capacity(), 4096)
        if n:
            assert_equal(table.query(0, n), 0)


def test_invalid_ranges_and_empty() raises:
    var values: List[Int] = [1, 2, 3]
    var tree = LazySegmentTree[IntAffineSum](values)
    var table = SparseTable[IntMin](values)
    for pair in [(-1, 0), (0, 4), (2, 1), (4, 4), (0, -1)]:
        with assert_raises():
            _ = tree.query(pair[0], pair[1])
        with assert_raises():
            tree.update(pair[0], pair[1], AffineUpdate(0, 9))
        with assert_raises():
            _ = table.query(pair[0], pair[1])
    for i in [-1, 3, 99]:
        with assert_raises():
            _ = tree.get(i)
    check_ranges(tree, values)
    var empty_values = List[Int]()
    var empty = LazySegmentTree[IntAffineSum](empty_values)
    var static_empty = SparseTable[IntMax](empty_values)
    empty.update(0, 0, AffineUpdate(1, 3))
    assert_equal(empty.query(0, 0), 0)
    assert_equal(empty.aggregate_all(), 0)
    assert_equal(static_empty.query(0, 0), IntMax.identity())
    with assert_raises():
        _ = empty.get(0)
    with assert_raises():
        _ = static_empty.query(0, 1)


def test_slice_snapshots_and_root_ref() raises:
    var words: List[String] = ["skip", "a", "bb", "skip"]
    var tree = LazySegmentTree[AssignText](words[1:3])
    words[1] = "changed"
    ref root = tree.aggregate_all_ref()
    assert_equal(root, "abb")
    tree.update(0, 2, Optional[String]("z"))
    assert_equal(tree.aggregate_all_ref(), "zz")
    var empty = LazySegmentTree[AssignText](words[1:1])
    assert_equal(empty.aggregate_all_ref(), "")

    var values: List[Int] = [0, 5, 3, 0]
    var table = SparseTable[IntMin](values[1:3])
    values[1] = -1
    assert_equal(table.query(0, 2), 3)
    var empty_table = SparseTable[IntMin](values[1:1])
    assert_equal(empty_table.query(0, 0), IntMin.identity())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
