from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import PointerVector
from lifetime_probe import LifetimeProbe


def test_move_only_clones_have_distinct_owners() raises:
    var v = PointerVector[LifetimeProbe]()
    var d = ArcPointer(List[Int](length=16, fill=0))
    var m = ArcPointer(0)
    for i in range(16):
        v.adopt(OwnedPointer(LifetimeProbe(i, d, m)))

    def duplicate(
        item: LifetimeProbe,
    ) raises {d, m} -> OwnedPointer[LifetimeProbe]:
        return OwnedPointer(LifetimeProbe(item.id, d, m))

    var copy = v.clone_with(duplicate)
    assert_equal(len(copy), 16)
    for i in range(16):
        assert_equal(copy[i].id, i)
        assert_true(Int(Pointer(to=copy[i])) != Int(Pointer(to=v[i])))
    _ = copy^
    for i in range(16):
        assert_equal(d[][i], 1)
        assert_equal(v[i].id, i)
    _ = v^
    for n in d[]:
        assert_equal(n, 2)


def test_failure_cleans_every_completed_prefix() raises:
    for fail in range(16):
        var d = ArcPointer(List[Int](length=16, fill=0))
        var m = ArcPointer(0)
        var v = PointerVector[LifetimeProbe]()
        var calls = 0

        def duplicate(
            item: LifetimeProbe,
        ) raises {d, m, fail, mut calls} -> OwnedPointer[LifetimeProbe]:
            calls += 1
            if item.id == fail:
                raise Error("clone failed")
            return OwnedPointer(LifetimeProbe(item.id, d, m))

        var empty = v.clone_with(duplicate)
        assert_equal(len(empty), 0)
        for i in range(16):
            v.adopt(OwnedPointer(LifetimeProbe(i, d, m)))
        with assert_raises():
            _ = v.clone_with(duplicate)
        assert_equal(calls, fail + 1)
        for i in range(16):
            assert_equal(v[i].id, i)
            assert_equal(d[][i], Int(i < fail))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
