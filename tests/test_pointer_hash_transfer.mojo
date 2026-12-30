"""Compare cross-policy ownership and conflicts with two dictionaries."""

from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import PointerHashMap
from hash_batch_model import collide, spread, Key
from lifetime_probe import LifetimeProbe


def _check[w: Int, v: Int]() raises:
    var source = PointerHashMap[Int, Int, collide, w]()
    var dest = PointerHashMap[Int, Int, spread, v]()
    var left = Dict[Int, Int]()
    var right = Dict[Int, Int]()
    var address = List[Int]()
    assert_false(dest.transfer(source, 0))
    assert_equal(dest.merge(source), 0)
    for i in range(193):
        var owner = OwnedPointer(i)
        address.append(Int(owner.ptr()))
        _ = source.insert(i, owner^)
        left[i] = i
        if i % 3 == 0:
            var other = OwnedPointer(-1 - i)
            _ = dest.insert(i, other^)
            right[i] = -1 - i
    var state = UInt32(20261230)
    for step in range(1024):
        state = state * 1664525 + 1013904223
        var k = Int(state >> 8) % 211
        var incoming = step % 2 == 0
        if step % 71 == 0:
            var count = 0
            var cap = source.capacity()
            var keys = List[Int]()
            for key in left:
                keys.append(key)
            for key in keys:
                if key not in right:
                    right[key] = left.pop(key)
                    count += 1
            assert_equal(dest.merge(source), count)
            assert_equal(source.capacity(), cap)
        elif incoming:
            var want = k in left and k not in right
            assert_equal(dest.transfer(source, k), want)
            if want:
                right[k] = left.pop(k)
        else:
            var want = k in right and k not in left
            assert_equal(source.transfer(dest, k), want)
            if want:
                left[k] = right.pop(k)
        assert_equal(len(source), len(left))
        assert_equal(len(dest), len(right))
        if step % 31 == 0:
            for i in range(193):
                assert_equal(i in source, i in left)
                assert_equal(i in dest, i in right)
                if i in left:
                    assert_equal(source[i], left[i])
                    if left[i] >= 0:
                        assert_equal(Int(Pointer(to=source[i])), address[i])
                if i in right:
                    assert_equal(dest[i], right[i])
                    if right[i] >= 0:
                        assert_equal(Int(Pointer(to=dest[i])), address[i])


def test_scalar_and_grouped_cross_transfers() raises:
    comptime for w in [1, 8, 16, 32, 64]:
        _check[1, w]()
        _check[w, 1]()


def test_preserve_representatives_conflicts_and_drop_once() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var a = PointerHashMap[Key, LifetimeProbe]()
    var b = PointerHashMap[Key, LifetimeProbe, probe_width=16]()
    for i in range(3):
        _ = a.insert(
            Key(i, 10 + i), OwnedPointer(LifetimeProbe(i, drops, moves))
        )
    _ = b.insert(Key(1, 41), OwnedPointer(LifetimeProbe(3, drops, moves)))
    var before = moves[]
    assert_false(b.transfer(a, Key(1, -1)))
    assert_true(b.transfer(a, Key(0, -1)))
    assert_equal(b.merge(a), 1)
    assert_equal(b.merge(a), 0)
    assert_equal(a.keys()[0].tag, 11)
    assert_equal(a[Key(1, 0)].id, 1)
    for k in b.keys():
        assert_equal(k.tag, 41 if k.rank == 1 else k.rank + 10)
        assert_equal(b[k].id, 3 if k.rank == 1 else k.rank)
    assert_equal(drops[], [0, 0, 0, 0])
    assert_equal(moves[], before)
    _ = a^
    assert_equal(drops[], [0, 1, 0, 0])
    _ = b^
    assert_equal(drops[], [1, 1, 1, 1])


@fieldwise_init
struct Fixed(not Movable):
    var id: Int


def test_transfer_immovable_values() raises:
    var a = PointerHashMap[Int, Fixed]()
    var b = PointerHashMap[Int, Fixed, collide, 64]()
    var owner = OwnedPointer[Fixed](init_with=lambda () -> Fixed: Fixed(7))
    var address = Int(owner.ptr())
    _ = a.insert(1, owner^)
    for _ in range(32):
        assert_true(b.transfer(a, 1))
        assert_equal(Int(Pointer(to=b[1])), address)
        b[1].id += 1
        assert_equal(a.merge(b), 1)
        assert_equal(Int(Pointer(to=a[1])), address)
    assert_equal(a[1].id, 39)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
