"""A row borrows the outer column descriptors."""

from std.collections import ImmSpan
from datastructures import zip_columns


def main() raises:
    var columns: List[List[Int]] = [[1], [2]]
    var rows = zip_columns(ImmSpan(columns))
    var row = rows[0]
    columns.append([99])
    print(row[1])
