"""A stable payload address cannot extend a borrow beyond extraction."""
from std.memory import OwnedPointer
from datastructures import PointerCircularBuffer


def main() raises:
    var ring = PointerCircularBuffer[Int](2)
    _ = ring.append(OwnedPointer(5))
    ref item = ring[0]
    var owner = ring.pop()
    print(item, owner[])
