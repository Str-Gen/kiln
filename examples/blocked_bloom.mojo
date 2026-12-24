"""Probe a batch, then confirm positives against an exact set."""

from std.collections import Set
from datastructures import BlockedBloomFilter, BloomHashOf


def main() raises:
    var registered: List[String] = ["amber", "cobalt", "copper"]
    var query: List[String] = ["clay", "cobalt", "linen", "amber", "tin"]
    var exact = Set[String]()
    for key in registered:
        exact.add(key.copy())
    var filter = BlockedBloomFilter[BloomHashOf[String], 5](512, 42)
    filter.insert_many[4](registered)
    var candidates = filter.may_contain_many[4](query)
    for i in range(len(query)):
        if candidates.test(i) and query[i] in exact:
            print(query[i])
