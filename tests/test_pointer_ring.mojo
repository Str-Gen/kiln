"""Pinned payloads, bounded end operations and exactly-once destruction."""
from std.collections.deque import Deque
from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import PointerCircularBuffer
from lifetime_probe import LifetimeProbe


def test_bounded_sequences() raises:
    for c in [0, 1, 2, 3, 7, 8, 17, 64]:
        var ring = PointerCircularBuffer[Int](c)
        var model = Deque[Int](maxlen=c)
        var addresses = List[Int](length=3000, fill=0)
        var state = UInt64(20261230)
        for i in range(len(addresses)):
            state = state * 6364136223846793005 + 1442695040888963407
            var op = Int(state >> 33) % 16
            if op < 12:
                var left = op % 2 == 0
                var owner = OwnedPointer(i)
                addresses[i] = Int(owner.ptr())
                var displaced = -1
                if c == 0:
                    displaced = i
                else:
                    if len(model) == c:
                        displaced = model[len(model) - 1 if left else 0]
                    if left:
                        model.appendleft(i)
                    else:
                        model.append(i)
                var old: Optional[OwnedPointer[Int]]
                if left:
                    old = ring.appendleft(owner^)
                else:
                    old = ring.append(owner^)
                assert_equal(Bool(old), displaced != -1)
                if old:
                    var item = old.take()
                    assert_true(not old)
                    assert_equal(item[], displaced)
                    assert_equal(Int(item.ptr()), addresses[displaced])
            elif op == 15 and i % 17 == 0:
                ring.clear()
                model.clear()
            elif len(model):
                var want = model.pop() if op % 2 else model.popleft()
                var got = ring.pop() if op % 2 else ring.popleft()
                assert_equal(got[], want)
                assert_equal(Int(got.ptr()), addresses[want])
            else:
                with assert_raises():
                    _ = ring.pop()
                with assert_raises():
                    _ = ring.popleft()
            assert_equal(ring.capacity(), c)
            assert_equal(len(ring), len(model))
            for j in range(len(model)):
                assert_equal(ring[j], model[j])
                assert_equal(Int(Pointer(to=ring[j])), addresses[model[j]])


@fieldwise_init
struct Pinned(not Movable):
    var number: Int


def test_in_place_and_checked_indices() raises:
    for c in [-1, Int.max]:
        with assert_raises():
            _ = PointerCircularBuffer[Pinned](c)
    var ring = PointerCircularBuffer[Pinned](2)
    var p = OwnedPointer[Pinned](init_with=lambda () -> Pinned: Pinned(7))
    var address = Int(p.ptr())
    assert_true(not ring.appendleft(p^))
    var moved = ring^
    for i in [-1, 1, 2, Int.max]:
        with assert_raises():
            _ = moved[i].number
    moved[0].number += 3
    var back = moved.pop()
    assert_equal(back[].number, 10)
    assert_equal(Int(back.ptr()), address)


def test_release_only_owned_values() raises:
    var counts = ArcPointer(List[Int](length=6, fill=0))
    var moves = ArcPointer(0)
    var ring = PointerCircularBuffer[LifetimeProbe](3)
    for i in range(3):
        var owner = OwnedPointer(LifetimeProbe(i, counts, moves))
        var before = moves[]
        _ = ring.append(owner^)
        assert_equal(moves[], before)
    var held = ring.appendleft(OwnedPointer(LifetimeProbe(3, counts, moves)))
    var detached = ring.popleft()
    var before = moves[]
    var moved = ring^
    moved.clear()
    moved.clear()
    assert_equal(moves[], before)
    assert_equal(counts[], [1, 1, 0, 0, 0, 0])
    assert_equal(held.value()[].id, 2)
    assert_equal(detached[].id, 3)
    _ = held^
    _ = detached^
    for i in [4, 5]:
        _ = moved.append(OwnedPointer(LifetimeProbe(i, counts, moves)))
    _ = moved^
    assert_equal(counts[], [1, 1, 1, 1, 1, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
