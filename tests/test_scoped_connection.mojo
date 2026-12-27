from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import Signal, Connection, ScopedConnection
from signal_model import Bus, push, once, fail


def test_identity_and_lifetime() raises:
    var first = Bus()
    var second = Bus()
    var a = first.connect(push[1])
    var b = first.connect(push[1])
    var c = second.connect(push[1])
    assert_true(a == a.copy())
    assert_true(a != b and a != c)
    var moved = first^
    var key = a.copy()
    key.disconnect()
    key.disconnect()
    assert_false(a.connected())
    assert_true(a.blocked())
    assert_true(b.connected() and c.connected())
    assert_equal(len(moved), 1)
    assert_equal(moved.collect(), 1)
    assert_equal(moved.collect(), 0)
    var scope = ScopedConnection(b)
    _ = moved^
    assert_false(b.connected())
    _ = scope^
    assert_true(c.connected())
    second.disconnect_all()
    assert_false(c.connected())
    assert_equal(len(second), 0)


def test_scope_and_self_removal() raises:
    var bus = Bus()
    var log = List[Int]()
    var a = bus.connect(once)
    var b = bus.connect(push[2])
    with ScopedConnection(b):
        _ = bus.emit(log, 1)
        assert_false(a.connected())
        _ = bus.emit(log, 2)
    assert_false(b.connected())
    assert_equal(log, [1, 3, 4])
    var c = bus.connect(fail)
    with assert_raises(contains="slot failure"):
        with ScopedConnection(c):
            _ = bus.emit(log, 7)
    assert_false(c.connected())
    assert_equal(len(bus), 0)


def test_release_move_and_reuse() raises:
    var bus = Bus()
    var a = bus.connect(push[3])
    var scoped = ScopedConnection(a)
    var moved = scoped^
    var c = moved.release()
    _ = moved^
    assert_true(a.connected() and c == a)
    for i in range(1000):
        var temp = bus.connect(push[2], group=i)
        temp.disconnect()
    assert_equal(len(bus), 1)
    assert_true(bus.collect() < 32)
    assert_true(a.connected())
    var end = ScopedConnection(c)
    _ = end^
    assert_equal(len(bus), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
