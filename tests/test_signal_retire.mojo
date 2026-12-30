"""Logical retirement across nested calls, errors, blockers and replacement."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import Signal, Connection, ConnectionBlock
from signal_model import Bus, push, fail


def _retire(
    mut bus: Bus, mut log: List[Int], n: Int, link: Connection
) raises -> Int:
    var copy = link.copy()
    link.disconnect_after_delivery()
    copy.disconnect_after_delivery()
    assert_true(copy.connected())
    assert_true(link.pending_disconnect())
    assert_equal(len(bus), 2)
    assert_equal(bus.collect(), 0)
    log.append(n)
    if n == 0:
        assert_true(bus.reprioritize(copy, 7))
        _ = bus.emit(log, 1)
        assert_true(link.pending_disconnect())
        with ConnectionBlock(link):
            _ = bus.emit(log, 2)
    return n


def test_nested_and_blocked() raises:
    var bus = Bus()
    var first = bus.connect(_retire)
    var other = bus.connect(push[10], group=1)
    var log = List[Int]()
    assert_false(first.pending_disconnect())
    assert_equal(bus.emit(log, 0).value(), 10)
    assert_equal(log, [0, 11, 1, 12, 10])
    assert_false(first.connected())
    assert_false(first.pending_disconnect())
    assert_equal(len(bus), 1)
    assert_equal(bus.collect(), 1)
    other.disconnect_after_delivery()
    other.disconnect_after_delivery()
    first.disconnect_after_delivery()
    assert_equal(len(bus), 0)
    assert_equal(bus.collect(), 1)


def _catch(
    mut bus: Bus, mut log: List[Int], n: Int, link: Connection
) raises -> Int:
    if n == 0:
        with assert_raises(contains="inner"):
            _ = bus.emit(log, 1)
        assert_true(link.pending_disconnect())
        assert_true(link.connected())
        return 0
    link.disconnect_after_delivery()
    raise Error("inner")


def test_unwind_and_stop() raises:
    var bus = Bus()
    var log = List[Int]()
    var first = bus.connect(_catch)
    var later = bus.connect(fail)
    with assert_raises(contains="slot failure"):
        _ = bus.emit(log, 0)
    assert_false(first.connected())
    assert_true(later.connected())
    assert_equal(len(bus), 1)
    later.disconnect()
    var link = bus.connect(push[3])

    def stop(var item: Int) raises {link} -> Bool:
        link.disconnect_after_delivery()
        assert_true(link.pending_disconnect())
        return False

    assert_false(bus.visit(log, 2, stop))
    assert_false(link.connected())
    assert_equal(len(bus), 0)
    var last = bus.connect(push[4])

    def reject(var item: Int) raises {last} -> Bool:
        last.disconnect_after_delivery()
        raise Error("combine failed")

    with assert_raises(contains="combine failed"):
        _ = bus.visit(log, 1, reject)
    assert_false(last.connected())
    assert_equal(bus.depth(), 0)


comptime Batch = Signal[List[Connection], Int, Int]


def _schedule(
    mut bus: Batch, mut links: List[Connection], n: Int, c: Connection
) raises -> Int:
    for i in range(len(links)):
        links[i].disconnect_after_delivery()
        links[i].disconnect_after_delivery()
        if i % 3 == 0:
            links[i].disconnect()
            assert_false(links[i].pending_disconnect())
    assert_equal(bus.collect(), (len(links) + 2) // 3)
    if n == 1:
        bus.disconnect_all()
    elif n == 2:
        bus = Batch()
    _ = bus.connect(_return)
    return 0


def _return(
    mut bus: Batch, mut links: List[Connection], n: Int, c: Connection
) raises -> Int:
    return 1


def test_queue_growth_and_invalidation() raises:
    for replacement in range(3):
        var bus = Batch()
        var links = List[Connection]()
        var first = bus.connect(_schedule)
        for i in range(1025):
            links.append(bus.connect(_return, once=i % 5 == 0))
        var result = bus.emit(links, replacement)
        assert_equal(result.value(), 1 if replacement == 0 else 0)
        for link in links:
            assert_false(link.connected())
            assert_false(link.pending_disconnect())
        assert_equal(first.connected(), replacement == 0)
        first.disconnect()
        assert_equal(len(bus), 1)
        assert_equal(bus.depth(), 0)
        assert_equal(bus.emit(links, 0).value(), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
