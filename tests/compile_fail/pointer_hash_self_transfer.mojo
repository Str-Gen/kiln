"""Source and destination cannot be the same mutable map."""
from datastructures import PointerHashMap


def main() raises:
    var m = PointerHashMap[Int, Int]()
    print(m.transfer(m, 1))
