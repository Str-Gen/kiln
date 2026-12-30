"""Process an unordered snapshot in a fixed-size buffer."""
from std.collections import MutSpan
from datastructures import HashMap, HashEntry


def main() raises:
    var map = HashMap[Int, Int]()
    for i in range(17):
        _ = map.insert(i, i * i)
    var page = List[HashEntry[Int, Int]](
        length=3, fill=HashEntry(Int(0), Int(0))
    )
    var cursor = map.entry_cursor()
    var total = 0
    while cursor.remaining():
        var n = cursor.read(MutSpan(page))
        for i in range(n):
            total += page[i].value
    print(len(map), "squares sum to", total)
