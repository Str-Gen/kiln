from datastructures import Signal, Connection, ConnectionBlock

comptime Bus = Signal[Int, Int, Int]


def add(
    mut bus: Bus, mut total: Int, n: Int, connection: Connection
) raises -> Int:
    total += n
    return total


def main() raises:
    var bus = Bus()
    var total = 0
    var c = bus.connect(add)
    with ConnectionBlock(c):
        _ = bus.emit(total, 7)
    _ = bus.emit(total, 11)
    print(total)
