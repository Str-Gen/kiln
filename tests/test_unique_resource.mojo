from std.memory import ArcPointer, OwnedPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import ResourcePolicy, ResourceError, UniqueResource
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Tickets(ResourcePolicy):
    comptime Resource = Int
    var log: ArcPointer[List[Int]]

    def valid(self, value: Int) -> Bool:
        return value >= 0

    def release(mut self, var value: Int):
        self.log[].append(value)


def test_order_release_reset_and_invalid() raises:
    var log = ArcPointer(List[Int]())
    var owner = UniqueResource(Tickets(log), -1)
    assert_false(Bool(owner))
    with assert_raises(error=ResourceError.empty):
        _ = owner.get()
    owner.reset(17)
    assert_equal(owner.get(), 17)
    owner.reset(21)
    assert_equal(log[][0], 17)
    var ticket = owner.release()
    assert_equal(ticket.value(), 21)
    assert_false(Bool(owner.release()))
    owner.reset(8)
    owner.reset(-7)
    assert_false(Bool(owner))
    owner.reset(10)
    var moved = owner^
    moved.reset()
    moved.reset()
    moved.reset(13)
    assert_true(Bool(moved))
    _ = moved^
    var expected = [17, 8, 10, 13]
    assert_equal(log[], expected)


@fieldwise_init
struct ReleaseProbe(ResourcePolicy):
    comptime Resource = LifetimeProbe
    var releases: ArcPointer[List[Int]]

    def valid(self, value: LifetimeProbe) -> Bool:
        return value.id != 5

    def release(mut self, var value: LifetimeProbe):
        self.releases[][value.id] += 1


def test_move_only_and_standard_pointer_drop() raises:
    var d = ArcPointer(List[Int](length=32, fill=0))
    var m = ArcPointer(0)
    var r = ArcPointer(List[Int](length=32, fill=0))
    var owner = UniqueResource(ReleaseProbe(r), LifetimeProbe(0, d, m))
    for i in range(1, 16):
        owner.reset(LifetimeProbe(i, d, m))
        assert_equal(d[][i - 1], 1)
        if i == 8:
            var released = owner.release()
            assert_equal(released.value().id, 8)
            _ = released^
        var standard = OwnedPointer(LifetimeProbe(i + 16, d, m))
        _ = standard^
        assert_equal(d[][i + 16], 1)
    _ = owner^
    for i in range(16):
        assert_equal(r[][i], Int(i != 5 and i != 8))
        assert_equal(d[][i], 1)


def test_exception_releases_current_value() raises:
    var log = ArcPointer(List[Int]())
    with assert_raises(contains="resource"):
        var item = UniqueResource(Tickets(log), 13)
        item.reset(14)
        raise Error("resource")
    var expected = [13, 14]
    assert_equal(log[], expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
