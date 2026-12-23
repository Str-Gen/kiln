from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import StableHandle, StableVector
from lifetime_probe import LifetimeProbe
from std.memory import ArcPointer


def test_handles() raises:
    var v = StableVector[Int]()
    var foreign = StableVector[Int]()
    var handles = List[StableHandle]()
    var live = Dict[Int, Bool]()
    var ids = List[Int]()
    var s = UInt64(15)
    for i in range(700):
        s = s * 6364136223846793005 + 1442695040888963407
        var j = Int((s >> 17) % UInt64(len(ids) + 1))
        handles.append(v.insert(j, i))
        ids.insert(j, i)
        live[i] = True
        if i % 3 != 0:
            var at = Int((s >> 32) % UInt64(len(ids)))
            live[ids.pop(at)] = False
            v.erase(at)
        for k in range(len(ids)):
            assert_equal(v[k], ids[k])
            assert_equal(v.index(handles[ids[k]]), k)
        for k in range(len(handles)):
            assert_equal(v.contains(handles[k]), live[k])
    var other = foreign.insert(0, 0)
    with assert_raises():
        _ = v.index(other)
    with assert_raises():
        v.erase(-1)
    with assert_raises():
        _ = v.insert(len(v) + 1, 55)
    with assert_raises():
        _ = v[len(v)]
    var old = handles[ids[0]].copy()
    v.erase(0)
    _ = v.insert(0, 77)
    with assert_raises():
        _ = v.index(old)


def test_identity() raises:
    var d = ArcPointer(List[Int](length=65, fill=0))
    var m = ArcPointer(0)
    var v = StableVector[LifetimeProbe]()
    var h = v.insert(0, LifetimeProbe(0, d, m))
    var before = m[]
    for i in range(1, 65):
        _ = v.insert(0, LifetimeProbe(i, d, m))
    assert_true(m[] <= 65 * (before + 1))
    var moved = v^
    assert_equal(moved[moved.index(h)].id, 0)
    moved.erase(64)
    assert_equal(d[][0], 1)
    assert_false(moved.contains(h))


def test_owner_destroyed_and_rejected_insert() raises:
    var d = ArcPointer(List[Int](length=65, fill=0))
    var m = ArcPointer(0)
    var v = StableVector[LifetimeProbe]()
    var handles = List[StableHandle]()
    for i in range(64):
        handles.append(v.insert(i // 2, LifetimeProbe(i, d, m)))
    with assert_raises():
        _ = v.insert(65, LifetimeProbe(64, d, m))
    assert_equal(len(v), 64)
    _ = v^
    var new_owner = StableVector[Int]()
    for i in range(64):
        _ = new_owner.insert(i, i)
    for h in handles:
        assert_false(new_owner.contains(h))
    for count in d[]:
        assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
