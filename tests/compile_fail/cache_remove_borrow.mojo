"""A cache borrow cannot survive removal, even when the entry is returned."""
from datastructures import LRUCache


def main() raises:
    var c = LRUCache[Int, String](1)
    _ = c.put(1, "old")
    ref v = c.peek(1)
    var old = c.remove(1)
    print(v, old.value().key)
