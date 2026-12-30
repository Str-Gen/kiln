"""Fill a bounded output, then resume at the next logical row."""

from std.collections import ImmSpan, MutSpan
from datastructures import padded_columns, project_rows_into


def main() raises:
    var columns: List[List[Int]] = [[5, 6, 7], [20], [1, 2]]
    var rows = padded_columns(ImmSpan(columns), fill=0)
    var page: List[Int] = [-1, -1]

    def total(row: List[Int]) raises -> Int:
        var value = 0
        for item in row:
            value += item
        return value

    var start = 0
    while start < len(rows):
        var count = project_rows_into(rows, MutSpan(page), total, start=start)
        for i in range(count):
            print(page[i])
        start += count
