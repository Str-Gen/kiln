"""A snapshot would duplicate a unique owner."""
from std.memory import OwnedPointer
from datastructures import HashMap


def main() raises:
    var m = HashMap[Int, OwnedPointer[Int]]()
    _ = m.insert(7, OwnedPointer(3))
    var entries = m.entries()
    print(len(entries))
