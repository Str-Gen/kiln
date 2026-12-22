"""Read witnesses in original sequence coordinates."""

from datastructures import (
    longest_increasing_subsequence,
    increasing_subsequence_length,
)


def main() raises:
    var readings: List[Int] = [4, 1, 2, 2, 5, 3]
    print(longest_increasing_subsequence(readings))
    print(increasing_subsequence_length[True](readings))  # Ties allowed.
