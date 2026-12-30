"""Move a run between bounded queues and retain all displaced objects."""
from std.memory import OwnedPointer
from datastructures import PointerCircularBuffer


def main() raises:
    var pending = PointerCircularBuffer[Int](4)
    var active = PointerCircularBuffer[Int](2)
    _ = active.append(OwnedPointer(0))
    for i in range(1, 5):
        _ = pending.append(OwnedPointer(i))
    var retired = active.transfer(pending, 3)
    print("evicted", retired[0], retired[1])
    print("active", active[0], active[1], "pending", pending[0])
