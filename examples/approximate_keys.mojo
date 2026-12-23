"""Look up byte keys within one insertion, deletion or substitution."""

from datastructures import RadixMap, approximate_keys


def main() raises:
    var t = RadixMap[Int]()
    _ = t.insert([1, 2], 10)
    _ = t.insert([1, 3, 4], 20)
    _ = t.insert([255, 0, 1, 2], 30)
    var result = approximate_keys(t, [1, 2, 4], 1)
    for hit in result.matches:
        print(hit.key, hit.distance)
    print(result.visited_bytes, result.pruned_subtrees)
