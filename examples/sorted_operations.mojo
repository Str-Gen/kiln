"""Repair, select and regroup parts of an ordered work list."""

from datastructures import (
    gather,
    inplace_merge,
    sort_subrange,
    unsorted_interval,
)


def main() raises:
    var deadlines: List[Int] = [1, 2, 6, 4, 5, 6, 7]
    var (first, end) = unsorted_interval(deadlines)
    print(first, end)  # 2 5
    sort[stable=True](Span(deadlines)[first:end])
    print(deadlines)  # [1, 2, 4, 5, 6, 6, 7]

    var scores: List[Int] = [8, 3, 5, 1, 9, 2, 7]
    sort_subrange(scores, 2, 5)
    print(scores[2], scores[3], scores[4])  # 3 5 7

    var jobs: List[Int] = [1, 2, 3, 4, 5, 6]
    var (left, right) = gather(jobs, 3, lambda job: job % 2 == 0)
    print(left, right, jobs)  # 2 5 [1, 3, 2, 4, 6, 5]

    var arrivals: List[Int] = [1, 4, 6, 2, 3, 6, 9]
    inplace_merge(arrivals, 3)
    print(arrivals)  # [1, 2, 3, 4, 6, 6, 9]
