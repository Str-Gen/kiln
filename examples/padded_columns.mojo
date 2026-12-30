"""Fill missing cells using the row and column coordinates."""

from std.collections import ImmSpan
from datastructures import ColumnPadding, padded_columns


@fieldwise_init
struct _Missing(ColumnPadding, Movable):
    comptime Element = String

    def fill(self, row: Int, column: Int) -> String:
        return String("missing(", row, ",", column, ")")


def main() raises:
    var columns: List[List[String]] = [["Ada", "Tom"], [], ["yes"]]
    for row in padded_columns(ImmSpan(columns), _Missing()):
        print(row)
