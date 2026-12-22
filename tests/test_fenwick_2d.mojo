from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import Fenwick2D, FenwickTree


def _check(t: Fenwick2D, a: List[Int64], h: Int, w: Int) raises:
    assert_equal(t.shape(), (h, w))
    for i in range(h):
        for j in range(w):
            assert_equal(t.get(i, j), a[i * w + j])
    for top in range(h + 1):
        for left in range(w + 1):
            for bottom in range(top, h + 1):
                var total = Int64(0)
                for right in range(left, w + 1):
                    assert_equal(
                        t.rectangle_sum(top, left, bottom, right), total
                    )
                    if top == 0 and left == 0:
                        assert_equal(t.prefix_sum(bottom, right), total)
                    if right < w:
                        for i in range(top, bottom):
                            total += a[i * w + right]


def test_all_rectangles_after_each_edit() raises:
    var seed = UInt64(7301)
    for h in range(6):
        for w in range(6):
            var a = List[Int64](capacity=4097)
            for i in range(h * w):
                a.append(Int64((5 * i) % 11) - 7)
            var grid = Fenwick2D(h, w, a)
            var snapshot = grid.copy()
            var original = a.copy()
            _check(grid, a, h, w)
            for i in range(2 * h * w):
                seed = seed * 6364136223846793005 + 1442695040888963407
                var index = i if i < h * w else h * w * 2 - i - 1
                var delta = Int64(seed >> 32) % 59 - 29
                if i < h * w:
                    grid.add(index // w, index % w, delta)
                    a[index] += delta
                else:
                    grid.set(index // w, index % w, delta)
                    a[index] = delta
                _check(grid, a, h, w)
            a.clear()
            _check(snapshot, original, h, w)
            _check(Fenwick2D(h, w), List[Int64](length=h * w, fill=0), h, w)


def test_checked_cells_and_cancellation() raises:
    var m = Int64.max
    var low = Int64.min
    var a: List[Int64] = [m, m, low, low]
    var t = Fenwick2D(2, 2, a)
    with assert_raises():
        _ = t.prefix_sum(1, 2)
    with assert_raises():
        _ = t.rectangle_sum(1, 0, 2, 2)
    assert_equal(t.rectangle_sum(0, 1, 2, 2), -1)
    assert_equal(t.rectangle_sum(1, 1, 2, 2), low)
    assert_equal(t.prefix_sum(2, 2), -2)
    with assert_raises():
        t.add(0, 1, 1)
    with assert_raises():
        t.add(1, 1, -1)
    assert_equal(t.prefix_sum(2, 2), -2)
    assert_equal(t.get(0, 1), m)
    assert_equal(t.get(1, 1), low)
    t.set(1, 1, m)
    t.set(0, 0, low)
    assert_equal(t.prefix_sum(2, 2), -2)
    assert_equal(t.get(0, 0), low)
    assert_equal(t.get(1, 1), m)
    t.add(0, 0, m)
    assert_equal(t.get(0, 0), -1)
    assert_equal(t.prefix_sum(2, 2), m - 2)
    assert_equal(a, [m, m, low, low])


def test_invalid_shapes_and_bounds_are_atomic() raises:
    for size in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = Fenwick2D(size, 1)
        with assert_raises():
            _ = Fenwick2D(3, size)
    with assert_raises():
        _ = Fenwick2D(1 << 32, 1 << 32)
    with assert_raises():
        _ = Fenwick2D(Int.max // 16 + 1, 1)
    with assert_raises():
        _ = Fenwick2D(1, 2, [1])
    with assert_raises():
        _ = Fenwick2D(0, 3, [1])
    var none = Fenwick2D(Int.max, 0, [])
    assert_equal(none.prefix_sum(Int.max, 0), 0)
    var flat = Fenwick2D(0, Int.max)
    assert_equal(flat.rectangle_sum(0, 1, 0, Int.max), 0)
    with assert_raises():
        flat.set(0, 0, 0)
    with assert_raises():
        none.add(0, 0, 0)
    var t = Fenwick2D(2, 3, [1, 2, 3, 4, 5, 6])
    for bad in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            t.add(bad, 0, 1)
        with assert_raises():
            t.set(0, bad, 4)
        with assert_raises():
            _ = t.get(bad, 0)
        with assert_raises():
            _ = t.prefix_sum(bad, 0)
        with assert_raises():
            _ = t.rectangle_sum(bad, 0, bad, 0)
    with assert_raises():
        _ = t.prefix_sum(0, 4)
    with assert_raises():
        _ = t.rectangle_sum(2, 0, 1, 3)
    with assert_raises():
        _ = t.rectangle_sum(0, 2, 0, 1)
    with assert_raises():
        _ = t.rectangle_sum(0, -1, 0, 0)
    with assert_raises():
        _ = t.rectangle_sum(0, 4, 0, 4)
    _check(t, [1, 2, 3, 4, 5, 6], 2, 3)


def test_strips_and_fenwick_rows() raises:
    var n = 4097
    var a = List[Int64](length=n, fill_with=lambda i: Int64(i % 257) - 128)
    var wide = Fenwick2D(1, n, a)
    var tall = Fenwick2D(n, 1, a)
    var row = FenwickTree[DType.int64](a)
    for i in range(n):
        var j = (i * 313) % n
        var delta = Int64(i % 73) - 36
        wide.add(0, j, delta)
        tall.add(j, 0, delta)
        row.add(j, delta)
        var v = row.range_sum(min(i, j), max(i, j) + 1)
        assert_equal(wide.rectangle_sum(0, min(i, j), 1, max(i, j) + 1), v)
        assert_equal(tall.rectangle_sum(min(i, j), 0, max(i, j) + 1, 1), v)
    assert_equal(wide.prefix_sum(1, n), row.prefix_sum(n))
    assert_equal(tall.prefix_sum(n, 1), row.prefix_sum(n))


def test_rectangular_random_trace_and_live_capacity() raises:
    comptime Row = FenwickTree[DType.int64]
    var rows = List[Row]()
    var values = List[Int64](capacity=131071)
    for i in range(31):
        for j in range(65):
            values.append(Int64((i + j) % 9) - 5)
        rows.append(Row(values[65 * i : 65 * (i + 1)]))
    var matrix = Fenwick2D(31, 65, values)
    assert_equal(len(matrix._tree), 31 * 65)
    assert_equal(len(matrix._cells), 31 * 65)
    assert_true(
        matrix._cells.capacity() < 4096 and matrix._tree.capacity() < 4096
    )
    values.clear()
    var state = UInt64(7301)
    for turn in range(2048):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = Int(state >> 32)
        var y = Int(state & 0xFFFFFFFF)
        var i = x % 31
        var j = y % 65
        var v = Int64((y >> 17) % 73) - 36
        if turn % 2:
            matrix.add(i, j, v)
            rows[i].add(j, v)
        else:
            matrix.set(i, j, v)
            rows[i].set(j, v)
        var a = (x >> 8) % 32
        var b = (y >> 8) % 66
        var top = min(a, i)
        var bottom = max(a, i + 1)
        var left = min(b, j)
        var right = max(b, j + 1)
        var total = Int64(0)
        for r in range(top, bottom):
            total += rows[r].range_sum(left, right)
        assert_equal(matrix.rectangle_sum(top, left, bottom, right), total)
        assert_equal(matrix.get(i, j), rows[i].get(j))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
