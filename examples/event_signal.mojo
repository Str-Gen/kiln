from datastructures import Signal, Connection

comptime Bus = Signal[List[String], String, Int]


def log_event(
    mut bus: Bus, mut log: List[String], text: String, connection: Connection
) raises -> Int:
    log.append(text.copy())
    return len(log)


def main() raises:
    var bus = Bus()
    _ = bus.connect(log_event, group=1)
    _ = bus.connect(log_event, group=0)
    var log = List[String]()
    print("delivered", bus.emit(log, "start").value())
    print(log)
