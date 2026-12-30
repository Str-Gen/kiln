"""A changing fold needs one more state type than fields."""

from datastructures import TupleFold


def main() raises:
    var row = (1, 2)
    comptime Fold = TupleFold[Int, String]

    def step[
        i: Int
    ](var s: Fold.States[i], item: type_of(row).Ts[i]) raises -> Fold.States[
        i + 1
    ]:
        raise Error("unreachable")

    _ = Fold.apply(row, 7, step)
