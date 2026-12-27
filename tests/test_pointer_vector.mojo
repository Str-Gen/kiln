from std.memory import OwnedPointer, ArcPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import PointerVector, PointerContainerError, StableVector
from lifetime_probe import LifetimeProbe


def test_transfer_identity_and_lifetime() raises:
    var d = ArcPointer(List[Int](length=260, fill=0))
    var m = ArcPointer(0)
    var owners = PointerVector[LifetimeProbe]()
    var p = OwnedPointer(LifetimeProbe(0, d, m))
    var address = Int(p.ptr())
    var before = m[]
    owners.adopt(p^)
    assert_equal(m[], before)
    for i in range(1, 259):
        owners.insert(0, OwnedPointer(LifetimeProbe(i, d, m)))
    var moved = owners^
    assert_equal(Int(Pointer(to=moved[258])), address)
    var new_owner = OwnedPointer(LifetimeProbe(259, d, m))
    before = m[]
    var old = moved.replace(258, new_owner^)
    assert_equal(Int(old.ptr()), address)
    assert_equal(moved[258].id, 259)
    var detached = moved.extract(258)
    assert_equal(detached[].id, 259)
    assert_equal(m[], before)
    _ = moved^
    assert_equal(d[][0], 0)
    assert_equal(d[][259], 0)
    _ = old^
    _ = detached^
    for n in d[]:
        assert_equal(n, 1)


def test_order_matches_standard_owners_and_stable_vector() raises:
    var v = PointerVector[Int]()
    var direct = List[OwnedPointer[Int]]()
    var stable = StableVector[Int]()
    for i in range(257):
        var pos = (i * 17) % (i + 1)
        v.insert(pos, OwnedPointer(i))
        direct.insert(pos, OwnedPointer(i))
        _ = stable.insert(pos, i)
    while len(v):
        var pos = (len(v) * 13 + 27) % len(v)
        assert_equal(v[pos], direct[pos][])
        assert_equal(v[pos], stable[pos])
        var item = v.extract(pos)
        var expect = direct.pop(pos)
        assert_equal(item[], expect[])
        stable.erase(pos)
    assert_equal(len(v), 0)


def test_bad_positions_consume_arguments_and_preserve_vector() raises:
    var v = PointerVector[Int]()
    v.adopt(OwnedPointer(7))
    for pos in [-1, 1, Int.max]:
        with assert_raises[PointerContainerError]():
            _ = v[pos]
        with assert_raises[PointerContainerError]():
            _ = v.extract(pos)
        with assert_raises[PointerContainerError]():
            _ = v.replace(pos, OwnedPointer(8))
    var d = ArcPointer(List[Int](length=2, fill=0))
    var m = ArcPointer(0)
    var values = PointerVector[LifetimeProbe]()
    with assert_raises[PointerContainerError]():
        values.insert(1, OwnedPointer(LifetimeProbe(0, d, m)))
    with assert_raises[PointerContainerError]():
        _ = values.replace(0, OwnedPointer(LifetimeProbe(1, d, m)))
    assert_equal(d[][0], 1)
    assert_equal(d[][1], 1)
    assert_equal(v[0], 7)
    assert_equal(len(v), 1)


@fieldwise_init
struct Pinned(not Movable):
    var number: Int


def test_nonmovable_object_stays_in_place() raises:
    var owner = OwnedPointer[Pinned](init_with=lambda () -> Pinned: Pinned(7))
    var address = Int(owner.ptr())
    var source = PointerVector[Pinned]()
    var target = PointerVector[Pinned]()
    source.adopt(owner^)
    for _ in range(129):
        source.adopt(
            OwnedPointer[Pinned](init_with=lambda () -> Pinned: Pinned(9))
        )
    target.transfer(0, source, 0, 85)
    target[0].number = 11
    var item = target.extract(0)
    assert_equal(Int(item.ptr()), address)
    assert_equal(item[].number, 11)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
