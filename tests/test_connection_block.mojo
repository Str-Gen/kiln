from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import Connection, ConnectionBlock
from signal_model import Bus, push, fail


def test_nested_exception() raises:
    var bus = Bus()
    var c = bus.connect(push[1])
    var other = bus.connect(push[2])
    var log = List[Int]()
    with ConnectionBlock(c):
        assert_true(c.blocked())
        with ConnectionBlock(c):
            with ConnectionBlock(other):
                assert_false(Bool(bus.emit(log, 0)))
        _ = bus.emit(log, 1)
        assert_true(c.blocked())
    assert_false(c.blocked())
    _ = bus.emit(log, 2)
    assert_equal(log, [3, 3, 4])
    _ = bus.connect(fail, group=-1)
    with assert_raises(contains="slot failure"):
        with ConnectionBlock(c):
            _ = bus.emit(log, 3)
    assert_false(c.blocked())
    assert_equal(log, [3, 3, 4, -1])
    assert_equal(len(bus), 3)


def test_move_and_dead_owner() raises:
    var bus = Bus()
    var c = bus.connect(push[2])
    var scope = ConnectionBlock(c, initially_blocked=False)
    assert_false(scope.blocking())
    scope.block()
    scope.block()
    var moved = scope^
    assert_true(moved.blocking() and c.blocked())
    moved.unblock()
    moved.unblock()
    assert_false(c.blocked())
    _ = bus^
    assert_false(c.connected())
    moved.block()
    assert_true(moved.blocking())
    moved.unblock()
    assert_true(c.blocked())


def test_independent_guards() raises:
    var bus = Bus()
    var links = List[Connection]()
    var guards = List[ConnectionBlock]()
    var flags = List[Bool](length=27, fill=False)
    for _ in range(9):
        links.append(bus.connect(push[1]))
    for i in range(27):
        guards.append(ConnectionBlock(links[i % 9], initially_blocked=False))
    var seed = UInt64(157)
    for i in range(1024):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var ix = Int((seed >> 19) % 27)
        flags[ix] = Bool(seed >> 63)
        if flags[ix]:
            guards[ix].block()
        else:
            guards[ix].unblock()
        var count = 0
        for k in range(9):
            var blocked = flags[k] or flags[k + 9] or flags[k + 18]
            assert_equal(links[k].blocked(), blocked)
            count += Int(not blocked)
        var log = List[Int]()
        _ = bus.emit(log, i)
        assert_equal(len(log), count)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
