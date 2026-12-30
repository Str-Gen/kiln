"""Borrow a runtime number of columns and write the first column in place."""

from std.collections import MutSpan
from datastructures import zip_columns


def main() raises:
    var columns: List[List[Int]] = [[0, 0], [2, 3, 7], [20, 30]]
    var rows = zip_columns(MutSpan(columns))
    for row in rows:
        var total = row[0]
        for j in range(1, len(row)):
            total += row[j]
        row[0] = total
    print(columns[0])
