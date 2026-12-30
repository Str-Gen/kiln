"""Compare corresponding fields with a distinct type at each position."""

from std.builtin.rebind import downcast
from datastructures import tuple_pairs


def main() raises:
    comptime Record = Tuple[Int, String, Bool]
    var before = Record(7, "low", True)
    var after = Record(7, "high", False)
    var changes = List[Int]()

    def compare[i: Int](a: Record.Ts[i], b: Record.Ts[i]) raises {mut changes}:
        comptime T = downcast[Record.Ts[i], Equatable]
        if rebind[T](a) != rebind[T](b):
            changes.append(i)

    tuple_pairs(before, after, compare)
    print(changes)
