"""A bounded nested delivery finishes before the outer one resumes."""
from datastructures import Signal, Connection

comptime Bus = Signal[List[Int], Int, Int]


def relay(
    mut bus: Bus, mut seen: List[Int], event: Int, link: Connection
) raises -> Int:
    seen.append(bus.depth())
    if event > 0:
        _ = bus.emit(seen, event - 1)
    seen.append(-bus.depth())
    return event


def main() raises:
    var bus = Bus(max_depth=3)
    _ = bus.connect(relay)
    var seen = List[Int]()
    _ = bus.emit(seen, 2)
    print(seen)
