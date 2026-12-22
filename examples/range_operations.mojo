"""Reorder the pending part of a queue, leaving the sentinels in place."""

from datastructures import next_permutation, prev_permutation, rotate


def main() raises:
    var queue: List[String] = ["start", "a", "b", "c", "d", "end"]
    rotate(Span(queue)[1:5], 2)
    print(queue)  # start, c, d, a, b, end

    var jobs: List[Int] = [1, 1, 2]
    print(jobs)
    while next_permutation(jobs):
        print(jobs)  # [1, 2, 1], then [2, 1, 1]
    # The loop wrapped to the first arrangement.
    var advanced = prev_permutation(jobs)
    print(advanced, jobs)  # False, [2, 1, 1]
