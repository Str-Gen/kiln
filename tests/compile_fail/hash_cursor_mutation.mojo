"""Cursor reads cannot follow a structural edit."""
from datastructures import HashMap, HashEntry
from std.collections import MutSpan


def main() raises:
    var map = HashMap[Int, Int]()
    _ = map.insert(1, 2)
    var cursor = map.entry_cursor()
    map.clear()
    var out: List[HashEntry[Int, Int]] = [HashEntry(Int(0), Int(0))]
    print(cursor.read(MutSpan(out)))
