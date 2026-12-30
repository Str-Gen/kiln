"""Reject a field handler returning the wrong type for the next state."""

from datastructures import TupleFold


def main() raises:
    var row = Tuple[Int](7)

    def wrong[i: Int](var state: Int, x: type_of(row).Ts[i]) raises -> Int:
        return state

    _ = TupleFold[Int, String].apply(row, 2, wrong)
