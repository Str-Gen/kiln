from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    IntegerAxis,
    IntegerHistogram,
    DenseHistogram2D,
    SparseHistogram2D,
    project_rows,
    project_columns,
)


def _check(
    actual: IntegerHistogram, expected: IntegerHistogram, total: UInt64
) raises:
    assert_equal(len(actual), len(expected))
    assert_equal(actual.underflow(), expected.underflow())
    assert_equal(actual.overflow(), expected.overflow())
    var sum = actual.underflow() + actual.overflow()
    for i in range(len(actual)):
        assert_equal(actual[i], expected[i])
        sum += actual[i]
    assert_equal(sum, total)


def test_refill_all_marginals() raises:
    for r in [1, 3, 16]:
        for c in [1, 4, 9]:
            var a = IntegerAxis(-2, r - 2)
            var b = IntegerAxis(8, c + 8)
            var dense = DenseHistogram2D(a, b)
            var sparse = SparseHistogram2D(a, b)
            var rows = List[Int]()
            var cols = List[Int]()
            var weights = List[UInt64]()
            var s = UInt64(2301)
            for i in range(2048):
                s = s * 6364136223846793005 + 1442695040888963407
                var x = Int((s >> 32) % UInt64(r + 8)) - 6
                var y = Int((s >> 16) % UInt64(c + 8)) + 4
                var w = s % 31
                dense.fill(x, y, w)
                sparse.fill(x, y, w)
                rows.append(x)
                cols.append(y)
                weights.append(w)
            for rf in [False, True]:
                for cf in [False, True]:
                    var row = IntegerHistogram(-2, r - 2)
                    var col = IntegerHistogram(8, c + 8)
                    var total = UInt64(0)
                    for i in range(len(rows)):
                        var x = rows[i]
                        var y = cols[i]
                        if (rf or -2 <= x < r - 2) and (cf or 8 <= y < c + 8):
                            row.fill(x, weights[i])
                            col.fill(y, weights[i])
                            total += weights[i]
                    _check(
                        project_rows(dense, row_flows=rf, column_flows=cf),
                        row,
                        total,
                    )
                    _check(
                        project_columns(dense, row_flows=rf, column_flows=cf),
                        col,
                        total,
                    )
                    _check(
                        project_rows(sparse, row_flows=rf, column_flows=cf),
                        row,
                        total,
                    )
                    _check(
                        project_columns(sparse, row_flows=rf, column_flows=cf),
                        col,
                        total,
                    )


def test_sparse_huge_axis_and_unreachable_flow() raises:
    var huge = IntegerAxis(Int.min, -3)
    var short = IntegerAxis(Int.min, Int.min + 2)
    var h = SparseHistogram2D(short, huge)
    assert_equal(project_rows(h)[0], 0)
    h.set_count(-1, -1, 7)
    h.set_count(0, Int.max - 3, 3)
    h.set_count(0, Int.max - 2, 4)
    var rows = project_rows(h)
    assert_equal(rows.underflow(), 7)
    assert_equal(rows[0], 7)
    assert_equal(project_rows(h, column_flows=False)[0], 3)
    with assert_raises():
        _ = project_columns(h)
    h.set_count(-1, -1, 0)
    assert_equal(rows.underflow(), 7)


def test_marginal_overflow() raises:
    var axis = IntegerAxis(0, 2)
    var h = DenseHistogram2D(axis, axis)
    var s = SparseHistogram2D(axis, axis)
    h.fill(1, 1, UInt64.max)
    h.fill(1, 2)
    s.fill(1, 1, UInt64.max)
    s.fill(1, 2)
    with assert_raises():
        _ = project_rows(h)
    with assert_raises():
        _ = project_rows(s)
    assert_equal(project_columns(h)[1], UInt64.max)
    assert_equal(project_rows(h, column_flows=False)[1], UInt64.max)
    assert_equal(project_rows(s, column_flows=False)[1], UInt64.max)
    assert_equal(h.count(1, 2), 1)
    assert_equal(s.count(1, 2), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
