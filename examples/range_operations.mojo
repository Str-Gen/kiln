"""Reorder the pending part of a queue, leaving the sentinels in place."""

from datastructures import rotate


def main() raises:
    var queue: List[String] = ["start", "a", "b", "c", "d", "end"]
    rotate(Span(queue)[1:5], 2)
    print(queue)  # start, c, d, a, b, end
