"""The padding policy must produce the column element type."""

from std.collections import ImmSpan
from datastructures import ColumnPadding, padded_columns


@fieldwise_init
struct _Wrong(ColumnPadding, Movable):
    comptime Element = String

    def fill(self, row: Int, column: Int) -> String:
        return String(row, column)


def main():
    var columns: List[List[Int]] = [[1], [2, 3]]
    print(len(padded_columns(ImmSpan(columns), _Wrong())))
