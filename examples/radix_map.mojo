"""Look up an exact byte key and enumerate a compressed prefix."""

from datastructures import RadixMap


def main() raises:
    var routes = RadixMap[String]()
    _ = routes.insert([], "default")
    _ = routes.insert([10, 0, 1, 7], "a")
    _ = routes.insert([10, 0, 2, 8], "b")
    _ = routes.insert([10, 0], "subnet")
    print(routes.keys_with_prefix([10]))
    print(routes.borrow_value([10, 0, 2, 8]))
    _ = routes.erase([10, 0])
    print(routes.longest_prefix_length([10, 0, 9]).value())
