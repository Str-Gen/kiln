"""Consume a one-shot connection only at its first eligible call."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_true,
    assert_raises,
)
from std.memory import ArcPointer
from datastructures import Connection, ConnectionBlock, Signal
from signal_model import Bus, push, fail
from lifetime_probe import LifetimeProbe


def _recursive(
    mut bus: Bus, mut log: List[Int], event: Int, link: Connection
) raises -> Int:
    assert_false(link.connected())
    assert_true(link.blocked())
    assert_equal(len(bus), 1)
    assert_false(bus.reprioritize(link, 0))
    log.append(event)
    assert_equal(bus.collect(), 1)
    assert_equal(bus.emit(log, event + 10).value(), event + 11)
    return event


def test_nested_and_moved() raises:
    var bus = Bus()
    _ = bus.connect(push[1])
    var one = bus.connect(_recursive, once=True)
    var copy = one.copy()
    var log = List[Int]()
    assert_true(bus.reprioritize(copy, -1))
    var moved = bus^
    assert_equal(moved.emit(log, 2).value(), 3)
    assert_equal(log, [2, 13, 3])
    assert_false(one.connected())
    assert_false(copy.connected())
    assert_equal(moved.emit(log, 4).value(), 5)
    assert_equal(log, [2, 13, 3, 5])


def test_stopped_and_blocked() raises:
    var bus = Bus()
    var first = bus.connect(push[1])
    var link = bus.connect(push[2], once=True)
    var log = List[Int]()

    def stop(var item: Int) raises -> Bool:
        return False

    assert_false(bus.visit(log, 0, stop))
    assert_true(link.connected())
    first.disconnect()
    with ConnectionBlock(link):
        assert_false(Bool(bus.emit(log, 1)))
        assert_equal(len(bus), 1)
    assert_false(bus.visit(log, 2, stop))
    assert_false(link.connected())
    assert_equal(log, [1, 4])
    assert_equal(len(bus), 0)
    assert_true(bus.visit(log, 3, stop))


def test_error_consumption() raises:
    var bus = Bus()
    var bad = bus.connect(fail, once=True)
    var good = bus.connect(push[2], once=True)
    var log = List[Int]()
    with assert_raises(contains="slot failure"):
        _ = bus.emit(log, 0)
    assert_false(bad.connected())
    assert_true(good.connected())

    def reject(var item: Int) raises -> Bool:
        raise Error("reject")

    with assert_raises(contains="reject"):
        _ = bus.visit(log, 1, reject)
    assert_false(good.connected())
    assert_false(Bool(bus.emit(log, 2)))
    assert_equal(log, [-1, 3])
    assert_equal(bus.collect(), 2)


comptime OwnerBus = Signal[ArcPointer[List[Int]], Int, LifetimeProbe]


def _ticket(
    mut bus: OwnerBus,
    mut drops: ArcPointer[List[Int]],
    event: Int,
    link: Connection,
) raises -> LifetimeProbe:
    return LifetimeProbe(event, drops, ArcPointer(0))


def test_move_only_results() raises:
    var bus = OwnerBus()
    var drops = ArcPointer(List[Int](length=1, fill=0))
    for _ in range(129):
        _ = bus.connect(_ticket, once=True)
    var result = bus.emit(drops, 0)
    assert_equal(drops[][0], 128)
    assert_equal(result.value().id, 0)
    assert_false(Bool(bus.emit(drops, 0)))
    result = None
    assert_false(Bool(result))
    assert_equal(drops[][0], 129)
    assert_equal(bus.collect(), 129)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
