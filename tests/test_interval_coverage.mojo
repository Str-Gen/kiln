from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntervalCoverage, IntervalSet

comptime Coverage = IntervalCoverage


def _check(t: Coverage, a: List[Int], edge: Int) raises:
    var stride = 2 * edge + 1
    var cells = List[Bool](length=stride - 1, fill=False)
    var merged = IntervalSet[Int]()
    var count = 0
    var total = 0
    for i in range(stride):
        for j in range(i, stride):
            var c = a[i * stride + j]
            assert_equal(t.multiplicity(i - edge, j - edge), UInt64(c))
            if c:
                count += 1
                total += c
                merged.add(i - edge, j - edge)
                for k in range(i, j):
                    cells[k] = True
    var length = 0
    for b in cells:
        length += Int(b)
    var rebuilt = 0
    for span in merged.ranges():
        rebuilt += span.high - span.low
    assert_equal(rebuilt, length)
    assert_equal(t.covered_length(), UInt64(length))
    assert_equal(t.total_copies(), UInt64(total))
    assert_equal(len(t), count)


def test_all_multiplicities_and_exact_removals() raises:
    # Six intervals with endpoints chosen from the first four values.
    for pattern in range(729):
        var t = Coverage([0, -1, -2, 2, 1, -1, 2])
        var counts = List[Int](length=25, fill=0)
        var code = pattern
        for i in range(4):
            for j in range(i + 1, 4):
                counts[5 * i + j] = code % 3
                t.add(i - 2, j - 2, UInt64(code % 3))
                code //= 3
                _check(t, counts, 2)
        for i in range(4):
            for j in range(i + 1, 4):
                var copy = t.copy()
                var model = counts.copy()
                if model[5 * i + j]:
                    copy.remove(i - 2, j - 2)
                    model[5 * i + j] -= 1
                else:
                    with assert_raises():
                        copy.remove(i - 2, j - 2)
                _check(copy, model, 2)
        _check(t, counts, 2)


def test_every_edit_against_unit_cells_and_rebuilt_union() raises:
    var seed = UInt64(7601)
    var endpoints = List[Int](length=11, fill_with=lambda i: 5 - i)
    var t = Coverage(endpoints)
    endpoints.clear()
    var counts = List[Int](length=121, fill=0)
    for _ in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var a = Int(seed >> 32) % 11
        var b = Int(seed >> 17) % 11
        var i = min(a, b)
        var j = max(a, b)
        var index = 11 * i + j
        var copies = 1 + Int((seed >> 9) % 4)
        if seed % 2:
            t.add(i - 5, j - 5, UInt64(copies))
            if i != j:
                counts[index] += copies
        elif i == j or counts[index] >= copies:
            t.remove(i - 5, j - 5, UInt64(copies))
            if i != j:
                counts[index] -= copies
        else:
            with assert_raises():
                t.remove(i - 5, j - 5, UInt64(copies))
        _check(t, counts, 5)
    for i in range(11):
        for j in range(i + 1, 11):
            t.remove(i - 5, j - 5, UInt64(counts[11 * i + j]))
            counts[11 * i + j] = 0
            _check(t, counts, 5)


def test_extreme_endpoints_and_atomic_overflow() raises:
    var t = Coverage([Int.max, 0, Int.min])
    var m = UInt64.max
    t.add(Int.min, Int.max, m - 2)
    t.add(Int.min, 0, 2)
    assert_equal(t.covered_length(), m)
    assert_equal(t.total_copies(), m)
    with assert_raises():
        t.add(0, Int.max)
    with assert_raises():
        t.add(Int.min, Int.max, 3)
    with assert_raises():
        t.remove(Int.min, 0, 3)
    assert_equal(t.multiplicity(Int.min, 0), UInt64(2))
    assert_equal(t.multiplicity(0, Int.max), UInt64(0))
    assert_equal(t.multiplicity(Int.min, Int.max), m - 2)
    t.remove(Int.min, Int.max, m - 2)
    assert_equal(t.covered_length(), UInt64(1) << 63)
    t.add(0, Int.max)
    assert_equal(t.covered_length(), m)
    with assert_raises():
        t.remove(Int.min, Int.max)
    t.remove(Int.min, 0, 2)
    assert_equal(t.covered_length(), UInt64(Int.max))
    t.remove(0, Int.max)
    assert_equal(t.covered_length(), UInt64(0))


def test_empty_invalid_and_nonuniform_endpoints() raises:
    var t = Coverage([])
    assert_equal(len(t), 0)
    assert_equal(t.covered_length(), UInt64(0))
    with assert_raises():
        t.add(0, 0)
    t = Coverage([42, 42])
    t.add(42, 42, UInt64.max)
    t.remove(42, 42)
    assert_equal(t.total_copies(), UInt64(0))
    assert_equal(t.multiplicity(42, 42), UInt64(0))
    t = Coverage([9, -2, 8, 2, 3])
    t.add(-2, 3)
    t.add(2, 8)
    t.add(8, 9)
    for a, b in [(-2, 6), (8, 3), (7, 7), (-3, 9), (3, 10)]:
        with assert_raises():
            t.add(a, b)
        with assert_raises():
            t.remove(a, b, 0)
        with assert_raises():
            _ = t.multiplicity(a, b)
    with assert_raises():
        t.remove(2, 3)
    assert_equal(t.covered_length(), UInt64(11))
    t.remove(2, 8)
    assert_equal(t.covered_length(), UInt64(6))


def test_deep_shared_spans_and_reuse() raises:
    var n = 8193
    var t = Coverage(List[Int](length=n + 1, fill_with=lambda i: i))
    t.add(0, n)
    for i in range(0, n, 2):
        t.add(i, i + 1)
    assert_equal(t.covered_length(), UInt64(n))
    t.remove(0, n)
    assert_equal(t.covered_length(), UInt64((n + 1) // 2))
    for i in range(0, n, 2):
        t.remove(i, i + 1)
    assert_equal(len(t), 0)
    assert_equal(t.covered_length(), UInt64(0))
    t.add(1, n - 1)
    assert_equal(t.covered_length(), UInt64(n - 2))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
