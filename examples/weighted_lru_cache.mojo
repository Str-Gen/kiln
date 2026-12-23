from datastructures import WeightedLRUCache


def main() raises:
    var cache = WeightedLRUCache[String, String](8)
    _ = cache.put("a", "cat", 3)
    _ = cache.put("b", "frog", 4)
    _ = cache.touch("a")
    var evicted = cache.put("c", "rabbit", 6)
    for entry in evicted:
        print(entry.key, entry.value, entry.weight)
    print(cache.weight(), cache.budget())
