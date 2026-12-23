from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer
from datastructures import ByteRope
from datastructures.byte_rope import _Chunk


def _audit(link: ArcPointer[_Chunk]) raises -> Tuple[Int, Int]:
    ref node = link.ptr()[]
    if len(node.data):
        assert_true(len(node.data) <= 128)
        assert_true(not node.left and not node.right)
        assert_equal(node.height, 1)
        assert_equal(node.size, len(node.data))
        return len(node.data), 1
    assert_true(Bool(node.left) and Bool(node.right))
    var a, h = _audit(node.left.value())
    var b, k = _audit(node.right.value())
    assert_true(abs(h - k) <= 1)
    assert_equal(node.height, 1 + max(h, k))
    assert_equal(node.size, a + b)
    return a + b, 1 + max(h, k)


def _check(t: ByteRope, flat: List[UInt8]) raises:
    assert_equal(len(t), len(flat))
    assert_equal(t.to_list(), flat)
    assert_equal(Bool(t._root), len(flat) > 0)
    if t._root:
        var n, h = _audit(t._root.value())
        assert_equal(n, len(flat))
        var bits = 0
        while n:
            n = n // 2
            bits += 1
        assert_true(h <= 2 * bits)
    for i in range(len(flat)):
        assert_equal(t.get(i), flat[i])


def test_every_split_and_rejoin() raises:
    for n in [0, 1, 2, 127, 128, 129, 255, 256, 257, 513, 1025]:
        var a = List[UInt8](length=n, fill_with=lambda i: UInt8((i * 71) % 256))
        var t = ByteRope(a)
        for i in range(n + 1):
            var p, s = t.split(i)
            var left = List[UInt8]()
            var right = List[UInt8]()
            left.extend(a[:i])
            right.extend(a[i:])
            _check(p, left)
            _check(s, right)
            _check(p.concat(s), a)
        _check(t, a)


def test_one_sided_growth_and_removal() raises:
    var t = ByteRope()
    var a = List[UInt8]()
    for i in range(4097):
        var x = UInt8(i % 256)
        var piece = ByteRope([x])
        if i < 2048:
            t = t.concat(piece)
            a.append(x)
        else:
            t = piece.concat(t)
            a.insert(0, x)
        if i % 127 == 0:
            _check(t, a)
    var saved = t.copy()
    var flat = a.copy()
    for i in range(4097):
        var at_end = i % 3 == 0
        var left, right = t.split(len(t) - 1 if at_end else 1)
        var value = a.pop(len(a) - 1 if at_end else 0)
        if at_end:
            _check(right, [value])
            t = left^
        else:
            _check(left, [value])
            t = right^
        if i % 31 == 0 or len(a) == 0:
            _check(t, a)
    _check(saved, flat)


def test_branched_random_splices_and_rotations() raises:
    var seed = UInt64(7801)
    var a = List[UInt8](length=8193, fill_with=lambda i: UInt8(i % 251))
    var t = ByteRope(a)
    for i in range(1024):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var start = x % (len(a) + 1)
        var end = start + (x >> 12) % (min(len(a) - start, 384) + 1)
        var next = List[UInt8]()
        var saved = t.copy()
        if i % 3 == 0:
            var p, s = t.split(start)
            t = s.concat(p)
            next.extend(a[start:])
            next.extend(a[:start])
        else:
            var z = List[UInt8](
                length=(x >> 20) % 385, fill_with=lambda j: UInt8((x + j) % 256)
            )
            t = t.replace(start, end, ByteRope(z))
            next.extend(a[:start])
            next.extend(Span(z))
            next.extend(a[end:])
        assert_equal(saved.to_list(), a)
        a = next^
        assert_equal(t.to_list(), a)
        if t._root:
            _ = _audit(t._root.value())
        if i % 64 == 0:
            _check(t, a)


def test_invalid_ranges_and_exact_length_limit() raises:
    var one = ByteRope([7])
    var t = one.copy()
    for _ in range(62):
        t = t.concat(t)
    var head, tail = t.split(1)
    var huge = t.concat(tail)
    assert_equal(len(huge), Int.max)
    assert_equal(huge.get(Int.max - 1), UInt8(7))
    var before, last = huge.split(Int.max - 1)
    assert_equal(len(before), Int.max - 1)
    _check(last, [7])
    assert_equal(len(huge.replace(1, 2, one)), Int.max)
    with assert_raises():
        _ = huge.concat(head)
    with assert_raises():
        _ = huge.replace(0, 0, one)
    for i in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = one.split(i)
        with assert_raises():
            _ = one.get(i)
        with assert_raises():
            _ = one.replace(0, i, head)
        with assert_raises():
            _ = one.replace(i, 1, head)
    with assert_raises():
        _ = one.replace(1, 0, one)
    with assert_raises():
        _ = one.get(1)
    with assert_raises():
        _ = ByteRope().get(0)
    _check(one, [7])


def test_detached_bytes_and_shared_release() raises:
    var input = List[UInt8](length=515, fill_with=lambda i: UInt8(i % 256))
    var t = ByteRope(input[1:514])
    input.clear()
    var observer = WeakPointer[_Chunk](downgrade=t._root.value())
    var copy = t.copy()
    var flat = t.to_list()
    flat.clear()
    assert_equal(observer.strong_count(), UInt64(2))
    _ = t^
    assert_equal(observer.strong_count(), UInt64(1))
    _check(
        copy, List[UInt8](length=513, fill_with=lambda i: UInt8((i + 1) % 256))
    )
    _ = copy^
    assert_equal(observer.strong_count(), UInt64(0))


def test_asymmetric_joins_and_thin_residuals() raises:
    for m in [1, 127, 128, 129, 257, 513, 1025, 2049, 4097, 8193]:
        var a = List[UInt8](length=m, fill_with=lambda j: UInt8(j % 251))
        var left = ByteRope(a)
        for n in [1, 127, 128, 129, 257, 513, 1025, 2049, 4097, 8193]:
            var b = List[UInt8](length=n, fill=255)
            var right = ByteRope(b)
            var t = left.concat(right)
            var flat = a.copy()
            flat.extend(Span(b))
            _check(t, flat)
            for i in [m - 1, m, m + 1]:
                var first, second = t.split(i)
                if first._root:
                    _ = _audit(first._root.value())
                if second._root:
                    _ = _audit(second._root.value())
                assert_equal(first.concat(second).to_list(), flat)
            _check(left, a)
            _check(right, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
