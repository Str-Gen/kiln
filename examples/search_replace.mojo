"""Search and replace while keeping source coordinates."""

from datastructures import (
    WildcardPattern,
    rotation_offsets,
    z_array,
)


def main() raises:
    var word: List[Int] = [1, 2, 1, 2, 1, 2]
    print(z_array(word))  # [6, 0, 4, 0, 2, 0]

    var goal: List[Int] = [2, 1, 2, 1, 2, 1]
    print(rotation_offsets(word, goal))  # [1, 3, 5]

    var mask = WildcardPattern("data-?*\\.csv")
    print(mask.matches("data-β.csv"))
