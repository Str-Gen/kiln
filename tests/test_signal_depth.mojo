"""One balanced counter per owner on every exit path."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import Connection
from signal_model import Bus, push, fail


def _relay(
    mut bus: Bus, mut log: List[Int], n: Int, link: Connection
) raises -> Int:
    var d = bus.depth()
    log.append(d)
    if n:
        _ = bus.emit(log, n - 1)
    assert_equal(bus.depth(), d)
    log.append(-d)
    return d


def test_limits() raises:
    for limit in [Int.min, -1, 0]:
        with assert_raises(contains="invalid_depth"):
            _ = Bus(max_depth=limit)
    for limit in [1, 2, 3, 7, 16, 63]:
        var bus = Bus(max_depth=limit)
        var log = List[Int]()
        assert_equal(bus.depth(), 0)
        _ = bus.connect(_relay)
        var moved = bus^
        with assert_raises(contains="depth_limit"):
            _ = moved.emit(log, limit)
        assert_equal(moved.depth(), 0)
        assert_equal(len(log), limit)
        for i in range(limit):
            assert_equal(log[i], i + 1)
        log.clear()
        assert_equal(moved.emit(log, limit - 1).value(), 1)
        assert_equal(moved.depth(), 0)
        assert_equal(len(log), 2 * limit)
        for i in range(limit):
            assert_equal(log[i], i + 1)
            assert_equal(log[i + limit], i - limit)


def _catch(
    mut bus: Bus, mut log: List[Int], n: Int, link: Connection
) raises -> Int:
    assert_false(link.connected())
    assert_equal(len(bus), 0)
    with assert_raises(contains="depth_limit"):
        _ = bus.emit(log, n)
    assert_equal(bus.depth(), 1)
    return n


def test_catch_with_no_listeners() raises:
    var bus = Bus(max_depth=1)
    _ = bus.connect(_catch, once=True)
    var log = List[Int]()
    assert_equal(bus.emit(log, 3).value(), 3)
    assert_equal(bus.depth(), 0)
    assert_false(Bool(bus.emit(log, 4)))
    assert_equal(bus.depth(), 0)


def test_early_return_and_errors() raises:
    var bus = Bus(max_depth=1)
    var log = List[Int]()
    _ = bus.connect(push[1])
    _ = bus.connect(fail)

    def stop(var item: Int) raises -> Bool:
        return False

    def reject(var item: Int) raises -> Bool:
        raise Error("combine failed")

    assert_false(bus.visit(log, 0, stop))
    assert_equal(bus.depth(), 0)
    with assert_raises(contains="combine failed"):
        _ = bus.visit(log, 0, reject)
    assert_equal(bus.depth(), 0)
    with assert_raises(contains="slot failure"):
        _ = bus.emit(log, 0)
    assert_equal(bus.depth(), 0)
    assert_equal(log, [1, 1, 1, -1])


def _replace(
    mut bus: Bus, mut log: List[Int], n: Int, link: Connection
) raises -> Int:
    assert_equal(bus.depth(), 1)
    bus = Bus(max_depth=2)
    assert_equal(bus.depth(), 0)
    _ = bus.connect(_relay)
    return bus.emit(log, 1).value()


def test_owner_replacement() raises:
    var bus = Bus(max_depth=1)
    var old = bus.connect(_replace)
    var stale = bus.connect(push[1])
    var log = List[Int]()
    assert_equal(bus.emit(log, 1).value(), 1)
    assert_false(old.connected())
    assert_false(stale.connected())
    assert_equal(bus.depth(), 0)
    assert_equal(log, [1, 2, -2, -1])
    assert_true(Bool(bus.emit(log, 1)))
    assert_equal(bus.depth(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
