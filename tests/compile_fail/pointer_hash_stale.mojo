"""Holding a stale reference after clearing would outlive the payload."""
from std.memory import OwnedPointer
from datastructures import PointerHashMap


def main() raises:
    var jobs = PointerHashMap[Int, Int]()
    _ = jobs.insert(1, OwnedPointer(4))
    ref item = jobs[1]
    jobs.clear()
    print(item)
