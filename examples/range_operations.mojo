"""Reorder the pending part of a queue, leaving the sentinels in place."""

from datastructures import (
    first_mismatch,
    last_mismatch,
    minmax_indices,
    next_permutation,
    prev_permutation,
    rotate,
)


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

    var revised: List[Int] = [2, 3, 1, 4]
    print(first_mismatch(jobs, revised).value())  # 1
    print(last_mismatch(jobs, revised).value())  # 3, missing in jobs

    var delays: List[Int] = [7, 2, 2, 4, 7]
    var (first_low, last_high) = minmax_indices(delays).value()
    print(first_low, last_high)  # 1 4
