"""Make independent snapshots with a default or custom cloning rule."""
from std.memory import OwnedPointer
from datastructures import PointerCircularBuffer


def main() raises:
    var ring = PointerCircularBuffer[Int](3)
    _ = ring.append(OwnedPointer(4))
    _ = ring.appendleft(OwnedPointer(2))
    var saved = ring.clone()

    def doubled(value: Int) raises -> OwnedPointer[Int]:
        return OwnedPointer(value * 2)

    var scaled = ring.clone_with(doubled)
    ring[0] = -1
    print(ring[0], saved[0], scaled[0], scaled.capacity())
