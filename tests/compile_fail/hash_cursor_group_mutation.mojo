"""A grouped cursor still borrows both arrays between reads."""
from datastructures import HashMap, HashEntry
from std.collections import MutSpan


def main() raises:
    var map = HashMap[Int, Int, probe_width=64]()
    _ = map.insert(1, 2)
    _ = map.insert(2, 3)
    var cursor = map.entry_cursor()
    var out: List[HashEntry[Int, Int]] = [HashEntry(Int(0), Int(0))]
    print(cursor.read(MutSpan(out)))
    map.reserve(1024)
    print(cursor.read(MutSpan(out)))
