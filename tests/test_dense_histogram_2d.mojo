from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DenseHistogram2D, IntegerAxis


def test_all_cells_and_layout() raises:
    var s = UInt64(2101)
    for r in [1, 2, 7, 16]:
        for c in [1, 3, 8, 17]:
            var h = DenseHistogram2D(
                IntegerAxis(-8, r - 8), IntegerAxis(5, c + 5)
            )
            assert_equal(h.row_axis().low(), -8)
            assert_equal(h.column_axis().high(), c + 5)
            assert_equal(h.shape()[0], r + 2)
            assert_equal(h.shape()[1], c + 2)
            var d = Dict[Tuple[Int, Int], UInt64]()
            for i in range(-1, r + 1):
                for j in range(-1, c + 1):
                    var value = UInt64((i + 2) * 29 + j + 1)
                    h.set_count(i, j, value)
                    d[(i, j)] = value
            for _ in range(4096):
                s = s * 6364136223846793005 + 1442695040888963407
                var x = Int((s >> 32) % UInt64(r + 12)) - 14
                var y = Int((s >> 16) % UInt64(c + 10))
                var weight = s % 17
                h.fill(x, y, weight)
                var row = max(-1, min(r, x + 8))
                var col = max(-1, min(c, y - 5))
                d[(row, col)] += weight
            var flat = h.counts()
            var index = 0
            for i in range(-1, r + 1):
                for j in range(-1, c + 1):
                    assert_equal(h.count(i, j), d[(i, j)])
                    assert_equal(h.slot(i, j), index)
                    var pair = h.bin_indices(index)
                    assert_equal(pair[0], i)
                    assert_equal(pair[1], j)
                    assert_equal(flat[index], d[(i, j)])
                    index += 1
            assert_equal(index, len(flat))
            var snap = h.copy()
            h.set_count(-1, -1, 0)
            assert_equal(snap.count(-1, -1), flat[0])


def test_flow_corners_and_atomicity() raises:
    var h = DenseHistogram2D(
        IntegerAxis(Int.min + 1, Int.min + 2), IntegerAxis(Int.max - 1, Int.max)
    )
    for x in [Int.min, Int.min + 1, Int.max]:
        for y in [Int.min, Int.max - 1, Int.max]:
            h.fill(x, y, UInt64.max)
            with assert_raises():
                h.fill(x, y)
    assert_equal(h.counts(), List[UInt64](length=9, fill=UInt64.max))
    for i in [Int.min, -2, 2, Int.max]:
        with assert_raises():
            _ = h.count(i, 0)
        with assert_raises():
            _ = h.slot(1, i)
        with assert_raises():
            h.set_count(0, i, 0)
    for i in [Int.min, -1, 9, Int.max]:
        with assert_raises():
            _ = h.bin_indices(i)
    assert_equal(h.counts(), List[UInt64](length=9, fill=UInt64.max))


def test_shape_and_byte_overflow() raises:
    var narrow = IntegerAxis(0, 1)
    var widest = IntegerAxis(Int.min, -3)
    with assert_raises():
        _ = DenseHistogram2D(widest, narrow)
    with assert_raises():
        _ = DenseHistogram2D(narrow, widest)
    with assert_raises():
        _ = DenseHistogram2D(IntegerAxis(0, 1 << 31), IntegerAxis(0, 1 << 31))
    with assert_raises():
        _ = DenseHistogram2D(IntegerAxis(0, 1 << 32), IntegerAxis(0, 1 << 32))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
