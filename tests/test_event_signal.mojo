from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import Signal, Connection
from signal_model import Bus, push


def test_order_front_and_back() raises:
    var bus = Bus()
    var log = List[Int]()
    assert_false(Bool(bus.emit(log, 0)))
    _ = bus.connect(push[3])
    _ = bus.connect(push[0], group=Int.min)
    _ = bus.connect(push[5], group=Int.max)
    _ = bus.connect(push[4])
    _ = bus.connect(push[2], front=True)
    _ = bus.connect(push[1], front=True)
    assert_equal(len(bus), 6)
    assert_equal(bus.emit(log, 10).value(), 15)
    assert_equal(log, [10, 11, 12, 13, 14, 15])
    var other = Bus()
    assert_false(Bool(other.emit(log, 1)))
    assert_equal(len(log), 6)


def test_ties_against_group_lists() raises:
    var bus = Bus()
    var groups = List[List[Int]]()
    for _ in range(13):
        groups.append(List[Int]())
    for i in range(511):
        var g = (i * 17 + i // 3) % 13
        var front = i % 5 < 2
        if front:
            groups[g].insert(0, i % 3)
        else:
            groups[g].append(i % 3)
        if i % 3 == 0:
            _ = bus.connect(push[0], group=g - 6, front=front)
        elif i % 3 == 1:
            _ = bus.connect(push[1], group=g - 6, front=front)
        else:
            _ = bus.connect(push[2], group=g - 6, front=front)
    var log = List[Int]()
    _ = bus.emit(log, 7)
    var expected = List[Int]()
    for group in groups:
        for i in group:
            expected.append(i + 7)
    assert_equal(log, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
