"""Time ordered callbacks separately from setup and link replacement."""
from std.benchmark import keep
from datastructures import Signal, Connection
from value_timing import header, measure

comptime Bus = Signal[UInt64, Int, UInt64]


def _append(
    mut bus: Bus, mut digest: UInt64, n: Int, link: Connection
) raises -> UInt64:
    digest = digest * 65599 + UInt64(31 * (n + 1) + link.group())
    return digest


def _relay(
    mut bus: Bus, mut digest: UInt64, n: Int, link: Connection
) raises -> UInt64:
    digest = digest * 65599 + UInt64(41 + n)
    if n:
        _ = bus.emit(digest, n - 1)
    return digest


def _retire(
    mut bus: Bus, mut digest: UInt64, n: Int, link: Connection
) raises -> UInt64:
    link.disconnect_after_delivery()
    return _append(bus, digest, n, link)


def _run(n: Int) raises:
    var bus = Bus()
    _ = bus.connect(_relay, group=-1)
    for i in range(n):
        _ = bus.connect(_append, group=i % 7)
    var moving = bus.connect(_append, group=7)

    def construct() raises {n} -> UInt64:
        var s = Bus()
        var first = s.connect(_relay, group=-1)
        for i in range(n):
            _ = s.connect(_append, group=i % 7)
        var live = first.connected()
        keep(s)
        return UInt64(n + Int(live))

    def deliver() raises {mut bus} -> UInt64:
        var h = UInt64(0)
        return bus.emit(h, 0).value()

    def nested() raises {mut bus} -> UInt64:
        var h = UInt64(0)
        return bus.emit(h, 2).value()

    def reorder() raises {mut bus, moving} -> UInt64:
        var h = UInt64(0)
        _ = bus.reprioritize(moving, -2)
        _ = bus.emit(h, 0)
        _ = bus.reprioritize(moving, 7)
        return bus.emit(h, 0).value()

    def once() raises {n} -> UInt64:
        var s = Bus()
        for i in range(n):
            _ = s.connect(_append, group=i % 7, once=True)
        var h = UInt64(0)
        return s.emit(h, 0).value()

    def delayed() raises {n} -> UInt64:
        var s = Bus()
        for i in range(n):
            _ = s.connect(_retire, group=i % 7)
        var h = UInt64(0)
        return s.emit(h, 0).value()

    var reps = max(1, 2048 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, construct, repetitions=reps)
        measure(1, n, 1, sample, deliver, repetitions=reps)
        measure(2, n, 1, sample, nested, repetitions=reps)
        measure(3, n, 1, sample, reorder, repetitions=reps)
        measure(4, n, 1, sample, once, repetitions=reps)
        measure(5, n, 1, sample, delayed, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 1027]:
        _run(n)
