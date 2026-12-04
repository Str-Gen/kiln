from datastructures import FlatMap, FlatSet


def main() raises:
    var ports = FlatSet[Int]()
    for port in [443, 22, 8080, 443]:
        _ = ports.insert(port)
    print("Sorted ports:", ports.to_list())
    print("First port above 80:", ports.upper_bound(80).value())

    var services = FlatMap[Int, String]()
    _ = services.insert_or_assign(443, "https")
    _ = services.insert_or_assign(22, "ssh")
    _ = services.insert_or_assign(443, "secure web")
    print("Port 443:", services.borrow_value(443))
    var snapshot = services.entries()
    services.clear()
    for entry in snapshot:
        print(entry.key, entry.value)
