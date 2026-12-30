"""Clones are fresh and failure drops exactly the completed prefix."""
from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import PointerCircularBuffer
from lifetime_probe import LifetimeProbe


def test_independent_live_records() raises:
    for c in range(13):
        for n in range(c + 1):
            var x = PointerCircularBuffer[List[Int]](c)
            var expected = List[List[Int]]()
            for i in range(n):
                _ = x.appendleft(OwnedPointer[List[Int]]([i, i + 1]))
                expected.insert(0, [i, i + 1])
            var y = x.clone()
            var model = expected.copy()
            assert_equal(y.capacity(), c)
            assert_equal(len(y), n)
            for i in range(n):
                assert_true(Int(Pointer(to=x[i])) != Int(Pointer(to=y[i])))
                y[i].append(99)
                model[i].append(99)
                assert_equal(y[i], model[i])
                assert_equal(x[i], expected[i])
            x.clear()
            for i in range(n):
                assert_equal(y[i], model[i])


def test_failure_at_every_clone() raises:
    var drops = ArcPointer(List[Int](length=11, fill=0))
    var moves = ArcPointer(0)
    var source = PointerCircularBuffer[LifetimeProbe](11)
    for i in range(11):
        _ = source.append(OwnedPointer(LifetimeProbe(i, drops, moves)))
    source.rotate(4)
    for stop in range(12):
        var clones = ArcPointer(List[Int](length=11, fill=0))
        var seen = List[Int]()

        def duplicate(
            value: LifetimeProbe,
        ) raises {clones, moves, mut seen, stop} -> OwnedPointer[LifetimeProbe]:
            seen.append(value.id)
            if len(seen) > stop:
                raise Error("clone failed")
            return OwnedPointer(LifetimeProbe(value.id, clones, moves))

        if stop < 11:
            with assert_raises():
                _ = source.clone_with(duplicate)
        else:
            var result = source.clone_with(duplicate)
            assert_equal(len(result), 11)
            for i in range(11):
                assert_equal(result[i].id, source[i].id)
                assert_true(
                    Int(Pointer(to=result[i])) != Int(Pointer(to=source[i]))
                )
            assert_equal(clones[], List[Int](length=11, fill=0))
            _ = result^
        assert_equal(len(seen), min(stop + 1, 11))
        for i in range(11):
            var v = (i + 7) % 11
            assert_equal(source[i].id, v)
            assert_equal(clones[][v], Int(i < stop))
            if i < len(seen):
                assert_equal(seen[i], v)
        assert_equal(drops[], List[Int](length=11, fill=0))
    _ = source^
    assert_equal(drops[], List[Int](length=11, fill=1))


@fieldwise_init
struct Pinned(not Movable):
    var number: Int


def test_immovable_factory() raises:
    var x = PointerCircularBuffer[Pinned](3)
    var calls = 0

    def duplicate(item: Pinned) raises {mut calls} -> OwnedPointer[Pinned]:
        calls += 1
        return OwnedPointer[Pinned](
            init_with=lambda () -> Pinned: Pinned(item.number + 1)
        )

    var empty = x.clone_with(duplicate)
    assert_equal(len(empty), 0)
    assert_equal(empty.capacity(), 3)
    assert_equal(calls, 0)
    _ = x.append(OwnedPointer[Pinned](init_with=lambda () -> Pinned: Pinned(6)))
    var y = x.clone_with(duplicate)
    assert_equal(y[0].number, 7)
    assert_equal(x[0].number, 6)
    assert_equal(calls, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
