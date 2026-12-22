from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BinWindow,
    ExcludedMass,
    DenseHistogram2D,
    SparseHistogram2D,
    IntegerAxis,
    crop_and_rebin,
    project_rows,
    project_columns,
)


def _labels(n: Int, start: Int, end: Int, f: Int) raises -> List[Int]:
    var out = List[Int]()
    for _ in range(start + 1):
        out.append(-1)
    var g = 0
    var i = start
    while i < end:
        for _ in range(min(f, end - i)):
            out.append(g)
            i += 1
        g += 1
    while len(out) < n + 2:
        out.append(g)
    return out^


def test_all_window_pairs_and_partial_groups() raises:
    var a = IntegerAxis(-2, 3)
    var b = IntegerAxis(9, 13)
    var dense = DenseHistogram2D(a, b)
    var sparse = SparseHistogram2D(a, b)
    var total = UInt64(0)
    for x in range(-3, 4):
        for y in range(8, 14):
            var weight = UInt64((x + 4) * 11 + y)
            dense.fill(x, y, weight)
            sparse.fill(x, y, weight)
            total += weight
    for start in range(5):
        for end in range(start + 1, 6):
            for lo in range(4):
                for hi in range(lo + 1, 5):
                    for rf in range(1, 7):
                        var rows = BinWindow(start, end, rf)
                        var rx = _labels(5, start, end, rf)
                        for cf in range(1, 6):
                            var cols = BinWindow(lo, hi, cf)
                            var cy = _labels(4, lo, hi, cf)
                            for policy in [
                                ExcludedMass.to_flows,
                                ExcludedMass.discard,
                            ]:
                                var expected = DenseHistogram2D(
                                    IntegerAxis(0, rx[6]), IntegerAxis(0, cy[5])
                                )
                                var lost = UInt64(0)
                                for x in range(-3, 4):
                                    for y in range(8, 14):
                                        var i = rx[x + 3]
                                        var j = cy[y - 8]
                                        var weight = UInt64((x + 4) * 11 + y)
                                        if policy == ExcludedMass.discard and (
                                            i < 0
                                            or j < 0
                                            or i == rx[6]
                                            or j == cy[5]
                                        ):
                                            lost += weight
                                        else:
                                            expected.fill(i, j, weight)
                                var result = crop_and_rebin(
                                    dense, rows, cols, policy
                                )
                                var other = crop_and_rebin(
                                    sparse, rows, cols, policy
                                )
                                assert_equal(result.discarded, lost)
                                assert_equal(other.discarded, lost)
                                assert_equal(
                                    result.bins.counts(), expected.counts()
                                )
                                assert_equal(
                                    other.bins.counts(), expected.counts()
                                )
                                var p = project_rows(result.bins)
                                var q = project_columns(other.bins)
                                var sum = p.underflow() + p.overflow() + lost
                                for i in range(len(p)):
                                    sum += p[i]
                                assert_equal(sum, total)
                                sum = q.underflow() + q.overflow() + lost
                                for i in range(len(q)):
                                    sum += q[i]
                                assert_equal(sum, total)


def test_huge_indices_and_bounds() raises:
    for fields in [
        (-1, 5, 1),
        (2, 2, 1),
        (3, 2, 1),
        (0, 1, 0),
        (0, 2, Int.min),
    ]:
        with assert_raises():
            _ = BinWindow(fields[0], fields[1], fields[2])
    var axis = IntegerAxis(Int.min, -3)
    var h = SparseHistogram2D(axis, axis)
    var top = Int.max - 2
    var w = BinWindow(top - 5, top, Int.max)
    assert_equal(len(w), 1)
    assert_equal(w.index(Int.min), -1)
    assert_equal(w.index(top - 1), 0)
    assert_equal(w.index(Int.max), 1)
    assert_equal(w.source_range(0)[0], top - 5)
    assert_equal(w.source_range(0)[1], top)
    with assert_raises():
        _ = w.source_range(1)
    h.set_count(top - 1, top - 5, 17)
    var result = crop_and_rebin(h, w, w, ExcludedMass.to_flows)
    h.set_count(top - 1, top - 5, 0)
    assert_equal(result.bins.count(0, 0), 17)
    with assert_raises():
        _ = crop_and_rebin(h, w, BinWindow(0, Int.max, 2), ExcludedMass.discard)
    with assert_raises():
        _ = crop_and_rebin(h, w, BinWindow(0, top, 1), ExcludedMass.discard)


def test_checked_totals_and_corners() raises:
    var a = IntegerAxis(0, 4)
    var h = DenseHistogram2D(a, a)
    var w = BinWindow(1, 4, 2)
    assert_equal(w.source_range(1)[1], 4)
    h.fill(-1, -1, UInt64.max)
    h.fill(0, 0, 1)
    for policy in [ExcludedMass.to_flows, ExcludedMass.discard]:
        with assert_raises():
            _ = crop_and_rebin(h, w, w, policy)
    assert_equal(h.count(-1, -1), UInt64.max)
    h.set_count(0, 0, 0)
    h.fill(1, 1, UInt64.max)
    h.fill(2, 2, 1)
    with assert_raises():
        _ = crop_and_rebin(h, w, w, ExcludedMass.discard)
    assert_equal(h.count(2, 2), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
