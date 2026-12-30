"""Live priority and active order against explicit group lists."""
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import Connection, ConnectionBlock
from signal_model import Bus, push


def test_mutations() raises:
    var bus = Bus()
    var links = List[Connection]()
    var buckets = List[List[Int]]()
    for _ in range(7):
        buckets.append(List[Int]())
    comptime for i in range(17):
        links.append(bus.connect(push[i], group=i % 7 - 3))
        buckets[i % 7].append(i)
    var x = UInt64(20261230)
    for step in range(4096):
        x = x * 6364136223846793005 + 1442695040888963407
        var index = Int(x >> 33) % len(links)
        var dest = Int(x >> 17) % 7
        var front = Bool(x & 128)
        for k in range(7):
            for j in range(len(buckets[k])):
                if buckets[k][j] == index:
                    _ = buckets[k].pop(j)
                    break
        if front:
            buckets[dest].insert(0, index)
        else:
            buckets[dest].append(index)
        assert_true(bus.reprioritize(links[index], dest - 3, front=front))
        var log = List[Int]()
        _ = bus.emit(log, step)
        assert_equal(len(bus), len(links))
        var i = 0
        for k in range(7):
            for id in buckets[k]:
                assert_equal(links[id].group(), k - 3)
                assert_equal(log[i], id + step)
                i += 1
        assert_equal(len(log), i)


def test_owned_identity() raises:
    var bus = Bus()
    var other = Bus()
    var link = bus.connect(push[1], group=Int.max)
    var copy = link.copy()
    _ = bus.connect(push[2])
    assert_false(other.reprioritize(link, 1))
    assert_equal(copy.group(), Int.max)
    var log = List[Int]()
    var moved = bus^
    with ConnectionBlock(copy):
        assert_true(moved.reprioritize(link, Int.min))
        assert_true(link.blocked())
        _ = moved.emit(log, 0)
    assert_equal(copy.group(), Int.min)
    assert_true(copy == link)
    _ = moved.emit(log, 0)
    assert_equal(log, [2, 1, 2])
    copy.disconnect()
    assert_false(moved.reprioritize(link, 0))
    assert_equal(moved.collect(), 1)
    assert_equal(link.group(), Int.min)
    moved = Bus()
    assert_false(moved.reprioritize(link, 2))


def _elevate(
    mut bus: Bus, mut log: List[Int], event: Int, link: Connection
) raises -> Int:
    log.append(event)
    if event == 0:
        assert_true(bus.reprioritize(link, 4))
        _ = bus.emit(log, 10)
    return link.group()


def test_nested_order() raises:
    var bus = Bus()
    var link = bus.connect(_elevate)
    _ = bus.connect(push[2], group=2)
    var log = List[Int]()
    assert_equal(bus.emit(log, 0).value(), 2)
    assert_equal(log, [0, 12, 10, 2])
    assert_equal(link.group(), 4)
    assert_equal(bus.emit(log, 20).value(), 4)
    assert_equal(log, [0, 12, 10, 2, 22, 20])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
