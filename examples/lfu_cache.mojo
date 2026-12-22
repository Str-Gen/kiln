from datastructures import LFUCache


def main() raises:
    var cache = LFUCache[String, Int](2)
    _ = cache.put("hot", 12)
    _ = cache.put("old", 34)
    print(cache.get("hot").value())
    var gone = cache.put("new", 56)
    print(gone.value().key)  # old
    print(cache.frequency("hot").value())
