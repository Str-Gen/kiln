"""Lower a limit and process evictions in least-recent order."""
from datastructures import LRUCache


def main() raises:
    var hot = LRUCache[String, Int](3)
    _ = hot.put("one", 1)
    _ = hot.put("two", 2)
    _ = hot.put("three", 3)
    _ = hot.touch("one")
    for item in hot.set_capacity(1):
        print(item.key, item.value)
    print(hot.keys())
