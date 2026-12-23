from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import GapBuffer


def _check(g: GapBuffer, values: List[UInt8], cursor: Int) raises:
    assert_equal(g.cursor(), cursor)
    assert_equal(len(g), len(values))
    assert_true(g.gap_size() >= 0)
    assert_equal(g.to_list(), values)
    var left = g.left_view()
    var right = g.right_view()
    assert_equal(len(left), cursor)
    assert_equal(len(right), len(values) - cursor)
    for i in range(len(values)):
        assert_equal(g.get(i), values[i])
        if i < cursor:
            assert_equal(left[i], values[i])
        else:
            assert_equal(right[i - cursor], values[i])


def test_all_moves_and_overlapping_shifts() raises:
    for n in range(18):
        var a = List[UInt8](length=n, fill_with=lambda i: UInt8(i * 13))
        for start in range(n + 1):
            for gap in [0, 1, 3, n + 1]:
                var g = GapBuffer(a)
                assert_equal(g.move_to(start), 0)
                assert_equal(g.reserve_gap(gap), n if gap else 0)
                assert_true(g.gap_size() >= gap)
                for end in range(n + 1):
                    var h = g.copy()
                    var distance = max(end, start) - min(end, start)
                    assert_equal(h.move_to(end), distance if gap else 0)
                    _check(h, a, end)
                    assert_equal(h.move_to(start), distance if gap else 0)
                    _check(h, a, start)
                _check(g, a, start)


def test_random_flat_splices_and_reads() raises:
    var seed = UInt64(7701)
    var g = GapBuffer()
    var a = List[UInt8]()
    var cursor = 0
    for _ in range(8192):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var code = x % 7
        if code == 0:
            var dst = (x >> 8) % (len(a) + 1)
            var want = (
                max(dst, cursor) - min(dst, cursor)
            ) if g.gap_size() else 0
            assert_equal(g.move_to(dst), want)
            cursor = dst
        elif code == 1:
            var k = (x >> 8) % (min(cursor, 11) + 1)
            g.delete_before(k)
            for _ in range(k):
                cursor -= 1
                _ = a.pop(cursor)
        elif code == 2:
            var k = (x >> 8) % (min(len(a) - cursor, 11) + 1)
            g.delete_after(k)
            for _ in range(k):
                _ = a.pop(cursor)
        elif code == 3:
            var bytes = List[UInt8]()
            for j in range((x >> 12) % 9):
                bytes.append(UInt8((x >> (3 * j)) & 255))
            var moved = len(a) if len(bytes) > g.gap_size() else 0
            assert_equal(g.insert_all(bytes), moved)
            for byte in bytes:
                a.insert(cursor, byte)
                cursor += 1
        elif code == 4:
            var k = (x >> 13) % 17
            var moved = len(a) if k > g.gap_size() else 0
            assert_equal(g.reserve_gap(k), moved)
            assert_true(g.gap_size() >= k)
        else:
            var byte = UInt8(x & 255)
            var moved = len(a) if g.gap_size() == 0 else 0
            assert_equal(g.insert(byte), moved)
            a.insert(cursor, byte)
            cursor += 1
        _check(g, a, cursor)


def test_invalid_operations_preserve_all_runs() raises:
    var g = GapBuffer([0, 255, 1, 3])
    _ = g.move_to(2)
    _ = g.reserve_gap(1)
    var size = g.gap_size()
    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises():
            _ = g.move_to(bad)
        with assert_raises():
            _ = g.get(bad)
    with assert_raises():
        _ = g.get(4)
    for bad in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            g.delete_after(bad)
        with assert_raises():
            g.delete_before(bad)
    for bad in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = g.reserve_gap(bad)
    assert_equal(g.gap_size(), size)
    _check(g, [0, 255, 1, 3], 2)
    g.delete_before(2)
    g.delete_after(2)
    with assert_raises():
        g.delete_before()
    with assert_raises():
        g.delete_after()
    with assert_raises():
        _ = g.get(0)
    _check(g, [], 0)


def test_borrowed_spans_growth_and_copy_isolation() raises:
    var input = List[UInt8](capacity=65537)
    for i in range(256):
        input.append(UInt8(i))
    var g = GapBuffer(input[1:4])
    assert_equal(g.gap_size(), 0)
    _ = g.move_to(1)
    _ = g.insert_all(input[253:256])
    input.clear()
    var flat = g.to_list()
    flat[0] = 0
    var copy = g.copy()
    g.delete_before(4)
    _check(copy, [1, 253, 254, 255, 2, 3], 4)
    _check(g, [2, 3], 0)
    var local = GapBuffer()
    var moved = 0
    for i in range(65537):
        moved += local.insert(UInt8(i % 256))
    assert_true(moved < 2 * len(local))
    assert_equal(local.reserve_gap(1), 0)
    assert_equal(local.move_to(0), 65537)
    for _ in range(4096):
        assert_equal(local.insert(42), 0)
        local.delete_before()
    var distant = 0
    for _ in range(32):
        distant += local.move_to(len(local))
        distant += local.move_to(0)
    assert_equal(distant, 64 * 65537)
    for j in range(len(local)):
        assert_equal(local.get(j), UInt8(j % 256))


def test_shift_across_a_one_byte_gap_and_grow_in_middle() raises:
    for n in [2, 3, 7, 32, 63, 64, 65, 257]:
        var a = List[UInt8](length=n, fill_with=lambda i: UInt8(i % 256))
        var plus = a.copy()
        plus.append(42)
        var g = GapBuffer(plus)
        g.delete_before()
        assert_equal(g.gap_size(), 1)
        assert_equal(g.move_to(0), n)
        _check(g, a, 0)
        assert_equal(g.move_to(n), n)
        _check(g, a, n)
        var middle = n // 2
        _ = g.move_to(middle)
        var run = List[UInt8](length=3 * n + 1, fill=255)
        assert_equal(g.insert_all(run), n)
        var expected = List[UInt8]()
        expected.extend(a[:middle])
        expected.extend(Span(run))
        expected.extend(a[middle:])
        _check(g, expected, middle + len(run))
        g.delete_before(len(run))
        _check(g, a, middle)
        assert_equal(g.reserve_gap(1), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
