from datastructures import Signal, Connection, ScopedConnection

comptime Bus = Signal[Int, Int, Int]


def once(
    mut bus: Bus, mut total: Int, n: Int, connection: Connection
) raises -> Int:
    total += n
    connection.disconnect()
    return total


def main() raises:
    var bus = Bus()
    var total = 0
    var c = bus.connect(once)
    with ScopedConnection(c):
        _ = bus.emit(total, 7)
        _ = bus.emit(total, 11)
    print(total, "connected", c.connected())
