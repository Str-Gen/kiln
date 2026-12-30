"""Move-only payloads require an explicit cloning rule."""
from datastructures import PointerCircularBuffer


@fieldwise_init
struct Item(not Copyable, Movable):
    var key: Int


def main() raises:
    var ring = PointerCircularBuffer[Item](1)
    var copy = ring.clone()
    print(len(copy))
