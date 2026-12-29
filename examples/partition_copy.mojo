"""Separate readings without reordering or resizing any buffer."""

from datastructures import partition_copy


def main():
    var readings: List[Int] = [8, -1, 5, 0, -4]
    var good = List[Int](length=3, fill=0)
    var bad = List[Int](length=1, fill=0)
    var counts = partition_copy(readings, good, bad, lambda x: x >= 0)
    print(good, bad)
    print(counts.consumed(), "of", len(readings))
