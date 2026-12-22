"""Read witnesses in original sequence coordinates."""

from datastructures import (
    edit_script,
    levenshtein_distance,
    levenshtein_within,
    longest_common_subsequence,
    common_subsequence_length,
    longest_increasing_subsequence,
    increasing_subsequence_length,
)


def main() raises:
    var readings: List[Int] = [4, 1, 2, 2, 5, 3]
    print(longest_increasing_subsequence(readings))
    print(increasing_subsequence_length[True](readings))  # Ties allowed.
    var next: List[Int] = [2, 2, 3, 7]
    print(common_subsequence_length(readings, next))
    print(longest_common_subsequence(readings, next))  # Matched index pairs.
    print(levenshtein_distance(readings, next))
    print(levenshtein_within(readings, next, 2).or_else(-1))  # Over budget.
    for step in edit_script(readings, next):
        print(step.kind, step.source, step.target)
