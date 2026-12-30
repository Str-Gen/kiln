"""Acknowledge the first notification, then stop listening."""
from datastructures import Signal, Connection

comptime Bus = Signal[List[Int], Int, Int]


def receive(
    mut bus: Bus, mut seen: List[Int], event: Int, link: Connection
) raises -> Int:
    seen.append(event)
    return event


def main() raises:
    var bus = Bus()
    var seen = List[Int]()
    var receipt = bus.connect(receive, once=True)
    for code in [17, 23]:
        _ = bus.emit(seen, code)
    print(seen, receipt.connected())
