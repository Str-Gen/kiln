from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer
from datastructures import ByteHistory, ByteRope
from datastructures.byte_rope import _Chunk


def _check(h: ByteHistory, a: List[List[UInt8]], i: Int, k: Int) raises:
    assert_equal(h.limit(), k)
    assert_equal(h.undo_count(), i)
    assert_equal(h.redo_count(), len(a) - i - 1)
    assert_true(len(a) - 1 <= k)
    assert_equal(len(h), len(a[i]))
    assert_equal(h.snapshot().to_list(), a[i])
    for j in range(i):
        assert_equal(h._past[j].to_list(), a[j])
    for j in range(len(a) - i - 1):
        assert_equal(h._future[j].to_list(), a[len(a) - 1 - j])


def test_random_flat_timeline_against_all_versions() raises:
    var seed = UInt64(8001)
    for start_limit in [0, 1, 2, 5, 17, 129]:
        var a: List[List[UInt8]] = [[]]
        var i = 0
        var k = start_limit
        var h = ByteHistory(ByteRope(), k)
        for _ in range(1536):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var x = Int(seed >> 32)
            var op = x % 16
            if op < 4:
                assert_equal(h.undo(), i > 0)
                if i:
                    i -= 1
            elif op < 7:
                assert_equal(h.redo(), i + 1 < len(a))
                if i + 1 < len(a):
                    i += 1
            elif op == 7:
                k = (x >> 8) % 32
                h.set_limit(k)
            elif op == 8:
                h.clear_history()
                var keep = a[i].copy()
                a.clear()
                a.append(keep^)
                i = 0
            else:
                var length = len(a[i])
                var l = (x >> 6) % (length + 1)
                var r = l + (x >> 13) % (length - l + 1)
                var z = List[UInt8](
                    length=(x >> 21) % 37,
                    fill_with=lambda j: UInt8((j + x) % 256),
                )
                var next = List[UInt8]()
                if op == 9:
                    h.apply(ByteRope(z))
                    next = z^
                else:
                    h.replace(l, r, ByteRope(z))
                    next.extend(a[i][:l])
                    next.extend(Span(z))
                    next.extend(a[i][r:])
                while len(a) > i + 1:
                    _ = a.pop()
                a.append(next^)
                i += 1
            while len(a) > k + 1:
                if i:
                    _ = a.pop(0)
                    i -= 1
                else:
                    _ = a.pop()
            _check(h, a, i, k)


def test_pruning_policy_and_wrapped_deques() raises:
    var h = ByteHistory(ByteRope([0]), 128)
    for i in range(1, 1025):
        h.apply(ByteRope([UInt8(i % 256)]))
    assert_equal(h.undo_count(), 128)
    var copy = h.copy()
    for i in range(100):
        assert_true(h.undo())
        assert_equal(h.snapshot().get(0), UInt8((1023 - i) % 256))
    h.set_limit(103)
    assert_equal(h.undo_count(), 3)
    assert_equal(h.redo_count(), 100)
    for _ in range(3):
        assert_true(h.undo())
    assert_true(not h.undo())
    h.set_limit(2)
    assert_equal(h.redo_count(), 2)
    h.set_limit(99)
    assert_true(h.redo())
    assert_equal(h.snapshot().get(0), UInt8(922 % 256))
    assert_true(h.redo())
    assert_equal(h.snapshot().get(0), UInt8(923 % 256))
    assert_true(not h.redo())
    assert_equal(copy.undo_count(), 128)
    for _ in range(128):
        assert_true(copy.undo())
    assert_true(not copy.undo())
    assert_equal(copy.snapshot().get(0), UInt8(896 % 256))


def test_invalid_edits_keep_both_sides() raises:
    for bad in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = ByteHistory(ByteRope(), bad)
    var h = ByteHistory(ByteRope([1]), 3)
    h.apply(ByteRope([2]))
    h.apply(ByteRope([3]))
    assert_true(h.undo())
    var expected: List[List[UInt8]] = [[1], [2], [3]]
    for bad in [Int.min, -1, Int.max]:
        with assert_raises():
            h.set_limit(bad)
        with assert_raises():
            h.replace(bad, 1, ByteRope())
        with assert_raises():
            h.replace(0, bad, ByteRope([5]))
        _check(h, expected, 1, 3)
    with assert_raises():
        h.replace(1, 0, ByteRope())
    _check(h, expected, 1, 3)
    h.replace(0, 0, ByteRope())
    _check(h, [[1], [2], [2]], 2, 3)
    assert_true(not h.redo())
    h.set_limit(0)
    h.replace(0, 1, ByteRope())
    _check(h, [[]], 0, 0)
    assert_true(not h.undo())


def _watch(p: ArcPointer[_Chunk], mut seen: List[WeakPointer[_Chunk]]):
    seen.append(WeakPointer[_Chunk](downgrade=p))
    ref node = p.ptr()[]
    if node.left:
        _watch(node.left.value(), seen)
        _watch(node.right.value(), seen)


def _live(seen: List[WeakPointer[_Chunk]]) -> Int:
    var n = 0
    for p in seen:
        if p.strong_count():
            n += 1
    return n


def test_reclaim_unshared_nodes_and_keep_external_handles() raises:
    var seen = List[WeakPointer[_Chunk]]()
    var h = ByteHistory(ByteRope(List[UInt8](length=8192, fill=11)), 1)
    var saved = h.snapshot()
    _watch(saved._root.value(), seen)
    assert_equal(len(seen), 127)
    h.replace(0, 128, ByteRope([7]))
    h.apply(ByteRope())
    assert_equal(_live(seen), 127)
    assert_equal(saved.get(0), UInt8(11))
    saved = ByteRope()
    assert_true(_live(seen) > 0 and _live(seen) < 127)
    assert_equal(seen[0].strong_count(), UInt64(0))
    assert_true(h.undo())
    assert_equal(h.snapshot().get(0), UInt8(7))
    assert_true(h.redo())
    h.clear_history()
    assert_equal(_live(seen), 0)
    assert_equal(len(h), 0)


def test_abandoned_redo_branch_releases_every_node() raises:
    var h = ByteHistory(ByteRope([1]), 4)
    var seen = List[WeakPointer[_Chunk]]()
    for i in range(4):
        h.apply(ByteRope(List[UInt8](length=513, fill=UInt8(i))))
        _watch(h.snapshot()._root.value(), seen)
    for _ in range(4):
        assert_true(h.undo())
    assert_equal(_live(seen), 36)
    h.replace(0, 1, ByteRope([42]))
    assert_equal(_live(seen), 0)
    assert_true(not h.redo())
    assert_true(h.undo())
    assert_equal(h.snapshot().get(0), UInt8(1))


def test_length_overflow_keeps_the_redo_branch() raises:
    var big = ByteRope([255])
    for _ in range(62):
        big = big.concat(big)
    var h = ByteHistory(ByteRope([1]), 2)
    h.apply(big)
    h.apply(ByteRope([2]))
    assert_true(h.undo())
    with assert_raises():
        h.replace(0, 0, big)
    assert_equal(h.undo_count(), 1)
    assert_equal(h.redo_count(), 1)
    assert_equal(len(h), len(big))
    assert_true(h.redo())
    assert_equal(h.snapshot().to_list(), List[UInt8](length=1, fill=2))
    assert_true(h.undo())
    assert_true(h.undo())
    assert_equal(h.snapshot().get(0), UInt8(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
