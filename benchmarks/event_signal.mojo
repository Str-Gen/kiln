"""Measure grouped connections, steady delivery, blocking and early exit."""
from std.benchmark import keep
from datastructures import Signal, Connection, ConnectionBlock
from value_timing import header, measure

comptime Bus = Signal[UInt64, UInt64, UInt64]


def add(
    mut bus: Bus, mut total: UInt64, n: UInt64, c: Connection
) raises -> UInt64:
    total += n
    return total


def _run(n: Int) raises:
    var bus = Bus()
    var mixed = Bus()
    var blockers = List[ConnectionBlock]()
    for i in range(n):
        _ = bus.connect(add, group=i % 7)
        var c = mixed.connect(add, group=i % 7)
        if i % 2 == 0:
            blockers.append(ConnectionBlock(c))

    def deliver() raises {mut bus} -> UInt64:
        var total = UInt64(0)
        return bus.emit(total, 3).value()

    def filtered() raises {mut mixed} -> UInt64:
        var total = UInt64(0)
        return mixed.emit(total, 3).value()

    def stop() raises {mut bus} -> UInt64:
        var total = UInt64(0)

        def until(var x: UInt64) raises -> Bool:
            return x < 9

        _ = bus.visit(total, 3, until)
        return total

    def change() raises {n} -> UInt64:
        var stream = Bus()
        var links = List[Connection](capacity=n)
        for i in range(n):
            links.append(stream.connect(add, group=i % 7))
        for i in range(0, n, 2):
            links[i].disconnect()
        var total = UInt64(0)
        return stream.emit(total, 3).value()

    def direct() raises {n} -> UInt64:
        var total = UInt64(0)
        for _ in range(n):
            keep(total)
            total += 3
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, deliver)
        measure(1, n, 1, j, filtered)
        measure(2, n, 1, j, stop)
        measure(3, n, 1, j, change)
        measure(4, n, 1, j, direct)
    keep(blockers)


def main() raises:
    header()
    for n in [7, 257, 1027]:
        _run(n)
