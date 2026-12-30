"""Allow a listener to finish a nested exchange before disconnecting."""
from datastructures import Signal, Connection

comptime Bus = Signal[List[Int], Int, Int]


def finish(
    mut bus: Bus, mut log: List[Int], code: Int, link: Connection
) raises -> Int:
    log.append(code)
    link.disconnect_after_delivery()
    if code == 1:
        _ = bus.emit(log, 2)
    return code


def main() raises:
    var bus = Bus()
    var link = bus.connect(finish)
    var log = List[Int]()
    _ = bus.emit(log, 1)
    _ = bus.emit(log, 3)
    print(log, link.connected())
