"""Drain recent results in order of last use."""
from datastructures import LRUCache


def main() raises:
    var cache = LRUCache[String, Int](3)
    _ = cache.put("x", 10)
    _ = cache.put("y", 20)
    _ = cache.touch("x")
    while len(cache) > 0:
        var oldest = cache.pop_lru()
        print(oldest.value().key, oldest.value().value)
