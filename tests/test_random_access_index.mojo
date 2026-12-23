from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import RandomAccessIndex, StableHandle
from lifetime_probe import LifetimeProbe


def test_permutations() raises:
    var x = RandomAccessIndex[Int, Int]()
    x.reorder([])
    var handles = List[StableHandle]()
    var order = List[Int]()
    for k in range(6):
        assert_true(x.append(k, 100 + k))
        handles.append(x.handle(k))
        order.append(k)
    for code in range(720):
        var pool: List[Int] = [0, 1, 2, 3, 4, 5]
        var perm = List[Int]()
        var next = List[Int]()
        var rest = code
        for i in range(6):
            var j = pool.pop(rest % (6 - i))
            rest //= 6 - i
            perm.append(j)
            next.append(order[j])
        x.reorder(perm)
        order = next^
        for i in range(6):
            var k = order[i]
            assert_equal(x.key_at(i), k)
            assert_equal(x.index(handles[k]), i)
            assert_equal(x[i], 100 + k)
            assert_equal(x.lookup(k), 100 + k)


def test_mixed_edits() raises:
    var x = RandomAccessIndex[Int, Int]()
    var model = Dict[Int, Int]()
    var order = List[Int]()
    var s = UInt64(701)
    for i in range(2500):
        s = s * 6364136223846793005 + 1442695040888963407
        var k = Int((s >> 30) % 79)
        var op = Int(s % 5)
        if op < 2:
            assert_equal(x.append(k, i), k not in model)
            if k not in model:
                model[k] = i
                order.append(k)
        elif k in model:
            var h = x.handle(k)
            var j = 0
            while order[j] != k:
                j += 1
            _ = order.pop(j)
            if op == 2:
                assert_true(x.remove(k))
                _ = model.pop(k)
                with assert_raises():
                    _ = x.index(h)
            else:
                var dest = Int((s >> 11) % UInt64(len(order) + 1))
                x.relocate(h, dest)
                order.insert(dest, k)
                assert_equal(x.index(h), dest)
        else:
            assert_false(x.remove(k))
            with assert_raises():
                _ = x.handle(k)
        assert_equal(len(x), len(order))
        for j in range(len(order)):
            assert_equal(x.key_at(j), order[j])
            assert_equal(x[j], model[order[j]])
            assert_equal(x.index(x.handle(order[j])), j)


def test_rejection_atomicity() raises:
    var x = RandomAccessIndex[String, Int]()
    var other = RandomAccessIndex[String, Int]()
    _ = x.append("a", 1)
    var stale = x.handle("a")
    _ = x.remove("a")
    _ = x.append("a", 2)
    _ = x.append("b", 3)
    _ = other.append("a", 4)
    var h = x.handle("b")
    with assert_raises():
        x.relocate(stale, 0)
    with assert_raises():
        x.relocate(other.handle("a"), 1)
    with assert_raises():
        x.relocate(h, 2)
    with assert_raises():
        _ = x.key_at(-1)
    with assert_raises():
        _ = x[2]
    with assert_raises():
        _ = x.lookup("missing")
    with assert_raises():
        x.reorder([1])
    with assert_raises():
        x.reorder([1, 1])
    with assert_raises():
        x.reorder([1, 2])
    with assert_raises():
        x.reorder([1, -1])
    var moved = x^
    assert_equal(moved.index(h), 1)
    assert_equal(moved[0], 2)
    assert_equal(moved[1], 3)


def _own(d: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer(0)
    var x = RandomAccessIndex[Int, LifetimeProbe]()
    for i in range(128):
        _ = x.append(i, LifetimeProbe(i, d, moves))
    assert_false(x.append(0, LifetimeProbe(128, d, moves)))
    assert_equal(d[][128], 1)
    var perm = List[Int]()
    for i in range(128):
        perm.append((i * 37 + 7) % 128)
    var before = moves[]
    x.reorder(perm)
    for i in range(128):
        var h = x.handle(i)
        x.relocate(h, 0)
        assert_equal(x[0].id, i)
    assert_equal(moves[], before)
    var stale = x.handle(63)
    _ = x.remove(63)
    assert_equal(d[][63], 1)
    with assert_raises():
        _ = x.index(stale)


def test_ownership() raises:
    var d = ArcPointer(List[Int](length=129, fill=0))
    _own(d)
    for n in d[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
