"""Branch a bounded history while retaining an external snapshot."""

from datastructures import ByteHistory, ByteRope


def main() raises:
    var h = ByteHistory(ByteRope([10, 20, 30]), 2)
    h.replace(1, 2, ByteRope([0, 255]))
    var saved = h.snapshot()
    print(h.undo(), h.snapshot().to_list())
    print(h.redo(), h.snapshot().to_list())
    _ = h.undo()
    h.replace(0, 1, ByteRope())
    print(h.redo_count(), h.snapshot().to_list())
    print(saved.to_list())
