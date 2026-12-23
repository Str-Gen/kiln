"""Count rows while ignoring columns outside the observation window."""
from datastructures import (
    DenseHistogram2D,
    IntegerAxis,
    project_rows,
    project_columns,
)


def main() raises:
    var h = DenseHistogram2D(IntegerAxis(0, 3), IntegerAxis(10, 12))
    h.fill(1, 10, 5)
    h.fill(1, 12, 2)
    h.fill(-1, 11, 3)
    var rows = project_rows(h, column_flows=False)
    var cols = project_columns(h)
    print(rows[1], rows.underflow())
    print(cols[0], cols[1], cols.overflow())
