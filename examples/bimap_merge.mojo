"""Keep rejected relations for later review."""
from datastructures import BiMap


def main() raises:
    var assigned = BiMap[String, Int]()
    var incoming = BiMap[String, Int]()
    _ = assigned.insert("Alex", 10)
    _ = incoming.insert("Lee", 10)
    _ = incoming.insert("Sam", 12)
    print(
        assigned.merge(incoming), assigned.left_for(12), incoming.left_for(10)
    )
