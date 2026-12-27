from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import Signal, Connection, ConnectionBlock
from signal_model import Bus, push, fail


def nested(
    mut bus: Bus, mut log: List[Int], n: Int, c: Connection
) raises -> Int:
    log.append(n)
    if n == 0:
        _ = bus.connect(push[100], group=1)
        _ = bus.emit(log, 1)
    return n


def test_snapshot_and_nested_add() raises:
    var bus = Bus()
    var log = List[Int]()
    _ = bus.connect(nested)
    _ = bus.connect(push[10], group=2)
    assert_equal(bus.emit(log, 0).value(), 10)
    assert_equal(log, [0, 1, 101, 11, 10])
    _ = bus.emit(log, 2)
    assert_equal(log, [0, 1, 101, 11, 10, 2, 102, 12])


def reset(
    mut bus: Bus, mut log: List[Int], n: Int, c: Connection
) raises -> Int:
    bus.disconnect_all()
    _ = bus.connect(push[2])
    log.append(n)
    return n


def test_change_during_delivery() raises:
    var bus = Bus()
    var log = List[Int]()
    _ = bus.connect(reset)
    var later = bus.connect(push[3])
    assert_equal(bus.emit(log, 2).value(), 2)
    assert_false(later.connected())
    assert_equal(bus.emit(log, 1).value(), 3)
    assert_equal(log, [2, 3])


def test_stop_and_raise() raises:
    var bus = Bus()
    var log = List[Int]()
    var sum = 0

    def add(var value: Int) raises {mut sum} -> Bool:
        sum += value
        return sum < 4

    def reject(var value: Int) raises -> Bool:
        raise Error("combine failed")

    assert_true(bus.visit(log, 10, add))
    _ = bus.connect(push[1])
    _ = bus.connect(push[2])
    _ = bus.connect(fail)
    assert_false(bus.visit(log, 1, add))
    assert_equal(sum, 5)
    assert_equal(log, [2, 3])
    with assert_raises(contains="combine failed"):
        _ = bus.visit(log, 0, reject)
    with assert_raises(contains="slot failure"):
        _ = bus.emit(log, 0)
    assert_equal(log, [2, 3, 1, 1, 2, -1])


@fieldwise_init
struct Ticket(Movable):
    var number: Int


comptime Orders = Signal[Int, Ticket, Ticket]


def produce(
    mut bus: Orders, mut total: Int, order: Ticket, c: Connection
) raises -> Ticket:
    total += order.number
    return Ticket(total)


def test_movable_payload() raises:
    var bus = Orders()
    var state = 0
    var order = Ticket(4)
    _ = bus.connect(produce)
    _ = bus.connect(produce)
    var result = bus.emit(state, order)
    assert_equal(result.value().number, 8)
    assert_equal(order.number, 4)


def test_combiner_changes_next_slot() raises:
    var bus = Bus()
    _ = bus.connect(push[1])
    var middle = bus.connect(push[2])
    var last = bus.connect(push[3])
    var skip = ConnectionBlock(middle, initially_blocked=False)
    var log = List[Int]()

    def take(var value: Int) raises {mut skip, last} -> Bool:
        skip.block()
        last.disconnect()
        return True

    assert_true(bus.visit(log, 3, take))
    assert_equal(log, [4])
    skip.unblock()
    assert_equal(bus.emit(log, 4).value(), 6)
    assert_equal(log, [4, 5, 6])


def replace(
    mut bus: Bus, mut log: List[Int], n: Int, c: Connection
) raises -> Int:
    bus = Bus()
    _ = bus.connect(push[4])
    log.append(n)
    return n


def test_replacement_during_delivery() raises:
    var bus = Bus()
    var c = bus.connect(replace)
    var next_slot = bus.connect(push[2])
    var log = List[Int]()
    assert_equal(bus.emit(log, 2).value(), 2)
    assert_false(c.connected())
    assert_false(next_slot.connected())
    assert_equal(bus.emit(log, 1).value(), 5)
    assert_equal(log, [2, 5])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
