"""Repair, select and regroup parts of an ordered work list."""

from datastructures import unsorted_interval


def main() raises:
    var deadlines: List[Int] = [1, 2, 6, 4, 5, 6, 7]
    var (first, end) = unsorted_interval(deadlines)
    print(first, end)  # 2 5
    sort[stable=True](Span(deadlines)[first:end])
    print(deadlines)  # [1, 2, 4, 5, 6, 6, 7]
