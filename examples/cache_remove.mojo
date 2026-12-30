"""Invalidate one cached result and recover the original charge."""
from datastructures import LRUCache, WeightedLRUCache


def main() raises:
    var names = LRUCache[Int, String](2)
    _ = names.put(3, "Alice")
    print(names.remove(3).value().value)
    var pages = WeightedLRUCache[String, Int](8192)
    _ = pages.put("index", 7, 4096)
    var old = pages.remove("index")
    print(old.value().weight, pages.weight())
