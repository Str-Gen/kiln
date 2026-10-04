"""Intersect sparse and dense posting lists over 32-bit document IDs."""
from datastructures import RoaringBitmap


def main():
    var published = RoaringBitmap()
    for i in range(10000):
        _ = published.insert(UInt32(i))
    _ = published.insert(4000000000)
    var tagged = RoaringBitmap()
    for key in [7, 64, 9999, 4000000000, 4294967295]:
        _ = tagged.insert(UInt32(key))
    var matches = published & tagged
    print("Matching document IDs:", matches.to_list())
    print("Distinct IDs in either list:", len(published | tagged))
