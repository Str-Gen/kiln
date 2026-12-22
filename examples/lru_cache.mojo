from datastructures import LRUCache


def main() raises:
    var cache = LRUCache[String, Int](2)
    _ = cache.put("A", 10)
    _ = cache.put("B", 20)
    print(cache.get("A").value())
    _ = cache.get("missing")
    var victim = cache.put("C", 30)
    print(victim.value().key, victim.value().value)
    print(cache.keys())
