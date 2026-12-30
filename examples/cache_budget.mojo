"""Shed the smallest old prefix sufficient to meet a new charge limit."""
from datastructures import WeightedLRUCache


def main() raises:
    var files = WeightedLRUCache[String, Int](500)
    _ = files.put("a", 1, 100)
    _ = files.put("b", 2, 300)
    _ = files.put("c", 3, 50)
    for victim in files.set_budget(320):
        print(victim.key, victim.weight)
    print(files.keys(), files.weight())
