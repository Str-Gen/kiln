"""Move a listener ahead of its peers while keeping the original handle."""
from datastructures import Signal, Connection

comptime Bus = Signal[List[Int], Int, Int]


def record[
    id: Int
](mut bus: Bus, mut out: List[Int], event: Int, link: Connection) raises -> Int:
    out.append(id)
    return event


def main() raises:
    var bus = Bus()
    _ = bus.connect(record[1])
    var other = bus.connect(record[2])
    var output = List[Int]()
    _ = bus.emit(output, 0)
    _ = bus.reprioritize(other, -1)
    _ = bus.emit(output, 1)
    print(output)
    print(other.group())
