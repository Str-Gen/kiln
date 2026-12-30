from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import PieceTable


def _check(
    t: PieceTable, original: List[UInt8], added: List[UInt8], want: List[UInt8]
) raises:
    assert_equal(t._original, original)
    assert_equal(t._added, added)
    assert_equal(t.original_size(), len(original))
    assert_equal(t.added_size(), len(added))
    var order = t._order()
    assert_equal(t.piece_count(), len(order))
    assert_true(len(t._pieces) <= 2 * len(order) + 64)
    assert_equal(len(t), len(want))
    assert_equal(t.to_list(), want)
    var pos = 0
    var prev_end = -1
    var prev_source = False
    for i in order:
        ref p = t._pieces[i]
        var left = t._height(p.left)
        var right = t._height(p.right)
        assert_true(abs(left - right) <= 1)
        assert_equal(p.height, 1 + max(left, right))
        assert_equal(p.size, t._size(p.left) + p.length + t._size(p.right))
        assert_equal(p.count, t._count(p.left) + 1 + t._count(p.right))
        assert_true(p.length > 0)
        var bound = len(added) if p.added else len(original)
        assert_true(p.offset >= 0 and p.offset <= bound - p.length)
        assert_true(prev_source != p.added or prev_end != p.offset)
        prev_end = p.offset + p.length
        prev_source = p.added
        for j in range(p.offset, prev_end):
            var x = added[j] if p.added else original[j]
            assert_equal(x, want[pos])
            assert_equal(t.get(pos), x)
            pos += 1
    assert_equal(pos, len(want))


def _splice(a: List[UInt8], i: Int, j: Int, z: List[UInt8]) -> List[UInt8]:
    var out_bytes = List[UInt8]()
    out_bytes.extend(a[:i])
    out_bytes.extend(Span(z))
    out_bytes.extend(a[j:])
    return out_bytes^


def test_overlapping_replacements_exhaustively() raises:
    var a: List[UInt8] = [1, 2, 3, 4, 5, 6]
    var x: List[UInt8] = [0, 255, 42]
    for i in range(len(a) + 1):
        for j in range(i, len(a) + 1):
            var first = PieceTable(a)
            first.replace(i, j, x)
            var flat = _splice(a, i, j, x)
            for k in range(len(flat) + 1):
                for l in range(k, len(flat) + 1):
                    var options: List[List[UInt8]] = [[], [9], [255, 1, 7]]
                    for y in options:
                        var t = first.copy()
                        t.replace(k, l, y)
                        var added = x.copy()
                        added.extend(Span(y))
                        _check(t, a, added, _splice(flat, k, l, y))
            _check(first, a, x, flat)


def test_history_and_source_stability() raises:
    var a = List[UInt8](length=257, fill_with=lambda j: UInt8(j % 256))
    var added = List[UInt8]()
    var t = PieceTable(a)
    var flat = a.copy()
    var seed = UInt64(7901)
    for i in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var l = x % (len(flat) + 1)
        var r = l + (x >> 13) % (min(len(flat) - l, 31) + 1)
        var bytes = List[UInt8](
            length=(x >> 20) % 21, fill_with=lambda j: UInt8((x + j) % 256)
        )
        if i % 4 == 0:
            bytes.clear()
            t.erase(l, r)
        elif i % 4 == 1:
            r = l
            t.insert(l, Span(bytes))
        else:
            t.replace(l, r, bytes)
        added.extend(Span(bytes))
        flat = _splice(flat, l, r, bytes)
        bytes.clear()
        _check(t, a, added, flat)
    t.erase(0, len(t))
    _check(t, a, added, [])
    assert_true(t._pieces.capacity() <= 4)


def test_fragmentation_and_coalescing() raises:
    var t = PieceTable()
    var data = List[UInt8](length=513, fill_with=lambda j: UInt8(j % 256))
    for j in range(len(data)):
        t.insert(j, data[j : j + 1])
        assert_equal(t.piece_count(), 1)
    var added = data.copy()
    var flat = data.copy()
    for i in range(512, 0, -1):
        t.insert(i, [42])
        flat.insert(i, 42)
        added.append(42)
    assert_equal(t.piece_count(), 1025)
    _check(t, [], added, flat)
    for i in range(512, 0, -1):
        t.erase(2 * i - 1, 2 * i)
    assert_equal(t.piece_count(), 1)
    _check(t, [], added, data)
    t.insert(513, [99])
    added.append(99)
    data.append(99)
    assert_equal(t.piece_count(), 2)
    _check(t, [], added, data)


def test_empty_operations_and_errors_preserve_state() raises:
    var t = PieceTable()
    t.insert(0, [])
    t.erase(0, 0)
    _check(t, [], [], [])
    with assert_raises():
        _ = t.get(0)
    t.insert(0, [0, 255])
    t.insert(1, [2])
    var want: List[UInt8] = [0, 2, 255]
    for i in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            _ = t.get(i)
        with assert_raises():
            t.insert(i, [1])
        with assert_raises():
            t.replace(i, 3, [4])
        with assert_raises():
            t.erase(0, i)
        _check(t, [], [0, 255, 2], want)
    with assert_raises():
        _ = t.get(3)
    with assert_raises():
        t.replace(3, 2, [7])
    t.replace(2, 2, [])
    _check(t, [], [0, 255, 2], want)


def test_input_copy_and_catalog_offsets() raises:
    var bytes = List[UInt8](capacity=65537)
    for i in range(6):
        bytes.append(UInt8(i))
    var t = PieceTable(bytes[1:5])
    t.replace(0, 2, bytes[4:])
    bytes.clear()
    var flat = t.to_list()
    flat.clear()
    var copy = t.copy()
    t.erase(1, 3)
    _check(t, [1, 2, 3, 4], [4, 5], [4, 4])
    _check(copy, [1, 2, 3, 4], [4, 5], [4, 5, 3, 4])


def test_wide_erasures_of_many_pieces() raises:
    # Alternate sources so nothing coalesces, then cut huge ranges.
    comptime n = 3000
    var a = List[UInt8](length=n, fill_with=lambda j: UInt8(j % 251))
    var t = PieceTable(a)
    var added = List[UInt8]()
    var flat = List[UInt8]()
    for i in range(n):
        flat.append(a[i])
        flat.append(UInt8(i % 7))
        added.append(UInt8(i % 7))
        t.insert(2 * i + 1, [UInt8(i % 7)])
    assert_equal(t.piece_count(), 2 * n)
    _check(t, a, added, flat)
    var seed = UInt64(11)
    while len(flat):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 33)
        var l = x % len(flat)
        var r = min(len(flat), l + 1 + (x >> 9) % (len(flat) // 3 + 1))
        t.erase(l, r)
        flat = _splice(flat, l, r, [])
        _check(t, a, added, flat)
    assert_equal(t.piece_count(), 0)
    t.insert(0, [5])
    added.append(5)
    _check(t, a, added, [5])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
