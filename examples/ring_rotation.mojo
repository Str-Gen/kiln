"""Rotate a full ring and a partially filled owner queue."""
from std.memory import OwnedPointer
from datastructures import CircularBuffer, PointerCircularBuffer


def main() raises:
    var values = CircularBuffer[Int](3)
    var owners = PointerCircularBuffer[Int](5)
    for i in [3, 5, 7]:
        _ = values.append(i)
        _ = owners.append(OwnedPointer(i))
    values.rotate()
    owners.rotate(-1)
    print(values.to_list())
    print(owners[0], owners[1], owners[2])
