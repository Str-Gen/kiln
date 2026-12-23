from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SparseFenwick2D, Fenwick2D

comptime Cell = Tuple[Int, Int]
comptime Sparse = SparseFenwick2D


def _match(t: Sparse, grid: Fenwick2D) raises:
    var n, m = grid.shape()
    assert_equal(t.shape(), (n, m))
    for i in range(n):
        for j in range(m):
            assert_equal(t.get(i, j), grid.get(i, j))
    for top in range(n + 1):
        for left in range(m + 1):
            for bottom in range(top, n + 1):
                for right in range(left, m + 1):
                    assert_equal(
                        t.rectangle_sum(top, left, bottom, right),
                        grid.rectangle_sum(top, left, bottom, right),
                    )
            assert_equal(t.prefix_sum(top, left), grid.prefix_sum(top, left))


def test_every_declaration_subset_and_all_rectangles() raises:
    for mask in range(512):
        var coords = List[Cell]()
        var count = 0
        for i in range(8, -1, -1):
            if mask & (1 << i):
                coords.append((i // 3, i % 3))
                coords.append((i // 3, i % 3))
                count += 1
        var t = Sparse(3, 3, coords)
        var grid = Fenwick2D(3, 3)
        coords.clear()
        assert_equal(t.point_count(), count)
        for i in range(9):
            var r = i // 3
            var c = i % 3
            assert_equal(t.declared(r, c), Bool(mask & (1 << i)))
            if t.declared(r, c):
                t.add(r, c, Int64(i) - 4)
                grid.add(r, c, Int64(i) - 4)
            else:
                with assert_raises():
                    t.set(r, c, 1)
                with assert_raises():
                    t.add(r, c, 0)
            _match(t, grid)


def test_large_axes_compressed_queries() raises:
    var rows: List[Int] = [
        0,
        2,
        3,
        65,
        1234,
        1000000000,
        Int.max - 2,
        Int.max - 1,
    ]
    var cols: List[Int] = [
        1,
        2,
        15,
        127,
        128,
        10000000,
        Int.max - 17,
        Int.max - 1,
    ]
    var coords = List[Cell](capacity=131071)
    for i in range(8):
        for j in range(8):
            if (i + j) % 3:
                coords.append((rows[i], cols[j]))
    var t = Sparse(Int.max, Int.max, coords)
    var grid = Fenwick2D(8, 8)
    var state = UInt64(7501)
    for k in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var i = Int(state >> 32) % 8
        var j = Int(state >> 16) % 8
        var val = Int64(state % 101) - 50
        if not ((i + j) % 3):
            with assert_raises():
                t.add(rows[i], cols[j], val)
        elif k % 4 == 0:
            t.set(rows[i], cols[j], val)
            grid.set(i, j, val)
        else:
            t.add(rows[i], cols[j], val)
            grid.add(i, j, val)
        var top = rows[i]
        var left = cols[j]
        assert_equal(t.get(top, left), grid.get(i, j))
        assert_equal(
            t.prefix_sum(top + 1, left + 1), grid.prefix_sum(i + 1, j + 1)
        )
        assert_equal(
            t.rectangle_sum(top, left, Int.max, Int.max),
            grid.rectangle_sum(i, j, 8, 8),
        )
        assert_equal(t.prefix_sum(Int.max, Int.max), grid.prefix_sum(8, 8))
    # Every empty gap maps to one compressed endpoint.
    for i in range(8):
        for j in range(8):
            var a = 0 if i == 0 else rows[i - 1] + 1
            var b = 0 if j == 0 else cols[j - 1] + 1
            assert_equal(t.prefix_sum(a, b), grid.prefix_sum(i, j))
            assert_equal(t.prefix_sum(rows[i], cols[j]), grid.prefix_sum(i, j))
    var copy = t.copy()
    t = Sparse(0, 0, [])
    assert_equal(t.point_count(), 0)
    assert_equal(copy.prefix_sum(Int.max, Int.max), grid.prefix_sum(8, 8))


def test_collision_rejection_and_checked_cancellation() raises:
    # (1,1) occurs in the compressed columns of row ancestor 1 only.
    var t = Sparse(3, 3, [(0, 1), (0, 2), (1, 0), (2, 2)])
    var m = Int64.max
    t.set(0, 1, m)
    t.set(0, 2, m)
    t.set(1, 0, Int64.min)
    with assert_raises():
        _ = t.prefix_sum(1, 3)
    assert_equal(t.rectangle_sum(0, 2, 1, 3), m)
    assert_equal(t.prefix_sum(3, 3), m - 1)
    with assert_raises():
        t.add(0, 1, 1)
    with assert_raises():
        t.add(1, 0, -1)
    with assert_raises():
        t.set(1, 1, 1)
    assert_equal(t.get(1, 1), 0)
    assert_equal(t.prefix_sum(3, 3), m - 1)
    t.set(0, 2, Int64.min)
    with assert_raises():
        _ = t.prefix_sum(3, 3)
    assert_equal(t.prefix_sum(1, 3), -1)
    t.set(1, 0, m)
    assert_equal(t.prefix_sum(3, 3), m - 1)


def test_invalid_and_empty_rectangles() raises:
    _match(Sparse(0, 4, []), Fenwick2D(0, 4))
    _match(Sparse(4, 0, []), Fenwick2D(4, 0))
    var t = Sparse(4, 2, [])
    _match(t, Fenwick2D(4, 2))
    assert_true(not t.declared(1, 1))
    with assert_raises():
        t.set(1, 1, 0)
    with assert_raises():
        _ = Sparse(-1, 5, [])
    with assert_raises():
        _ = Sparse(5, -1, [])
    with assert_raises():
        _ = Sparse(0, 2, [(0, 1)])
    with assert_raises():
        _ = Sparse(3, 2, [(0, 0), (1, 2)])
    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises():
            _ = Sparse(4, 2, [(1, 0), (bad, 0)])
        with assert_raises():
            _ = t.get(bad, 0)
        with assert_raises():
            _ = t.declared(0, bad)
        with assert_raises():
            t.add(bad, 0, 1)
        with assert_raises():
            _ = t.prefix_sum(bad, 0)
        with assert_raises():
            _ = t.rectangle_sum(0, bad, 0, bad)
    with assert_raises():
        _ = t.rectangle_sum(4, 0, 3, 2)
    with assert_raises():
        _ = t.rectangle_sum(0, 1, 0, 0)
    assert_equal(t.prefix_sum(4, 2), 0)


def test_identical_column_and_duplicate_universe() raises:
    var coords = List[Cell]()
    for i in range(4097):
        coords.append((2 * i, 9))
        coords.append((2 * i, 9))
    var t = Sparse(10000, 10, coords)
    assert_equal(t.point_count(), 4097)
    for i in range(4097):
        t.add(2 * i, 9, 1)
    for i in range(4097):
        assert_equal(t.prefix_sum(2 * i, 10), Int64(i))
        assert_equal(t.prefix_sum(2 * i + 1, 9), 0)
        assert_equal(t.prefix_sum(2 * i + 1, 10), Int64(i + 1))


def test_compressed_storage_tracks_unique_sites() raises:
    var points = List[Cell](length=65537, fill=(5, 7))
    var single = Sparse(10, 10, points)
    assert_equal(single.point_count(), 1)
    assert_true(single._sites.capacity() < 64)
    assert_equal(len(single._blocks), 1)
    assert_equal(single._blocks[0].keys, [7])
    points.clear()
    # Row ancestors should keep only the union of columns in their span.
    for r in range(129):
        for c in range(33):
            if (r + 2 * c) % 5 == 0:
                points.append((r * 3, 2 * c))
    points.reverse()
    var t = Sparse(400, 200, points)
    for r, c in points:
        t.add(r, c, Int64(r + c))
    for k in range(129):
        ref block = t._blocks[k]
        var cols = List[Int]()
        var total = Int64(0)
        for c in range(33):
            var present = False
            for i in range(k & (k + 1), k + 1):
                if (i + 2 * c) % 5 == 0:
                    present = True
                    total += Int64(i * 3 + 2 * c)
            if present:
                cols.append(2 * c)
            assert_equal(Int64(block.before(2 * c + 1)), total)
        assert_equal(block.keys, cols)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
