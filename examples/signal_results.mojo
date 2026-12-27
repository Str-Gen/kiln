from datastructures import Signal, Connection

comptime Bus = Signal[Int, Int, Int]


def next_value(
    mut bus: Bus, mut total: Int, n: Int, connection: Connection
) raises -> Int:
    total += n
    return total


def main() raises:
    var bus = Bus()
    for _ in range(5):
        _ = bus.connect(next_value)
    var total = 0
    var values = List[Int]()

    def take(var value: Int) raises {mut values} -> Bool:
        values.append(value)
        return value < 6

    print("completed", bus.visit(total, 2, take))
    print(values)
