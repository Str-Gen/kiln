"""Shrinking the charge limit can invalidate a borrowed entry."""
from datastructures import WeightedLRUCache


def main() raises:
    var c = WeightedLRUCache[Int, String](2)
    _ = c.put(1, "old", 2)
    ref v = c.peek(1)
    var old = c.set_budget(0)
    print(v, len(old))
