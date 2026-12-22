"""Log isolated hits without allocating the Cartesian product."""
from datastructures import SparseHistogram2D, IntegerAxis


def main() raises:
    var axis = IntegerAxis(0, 1 << 40)
    var events = SparseHistogram2D(axis, axis)
    events.fill(3, 5, 4)
    events.fill(8, 9)
    events.set_count(8, 9, 0)
    for cell in events.occupied():
        print(cell.row, cell.column, cell.count)
    print("live", len(events), "table slots", events.capacity())
