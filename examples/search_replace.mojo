"""Search and replace while keeping source coordinates."""

from datastructures import (
    z_array,
)


def main() raises:
    var word: List[Int] = [1, 2, 1, 2, 1, 2]
    print(z_array(word))  # [6, 0, 4, 0, 2, 0]
