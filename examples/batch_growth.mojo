"""Rebase a saved bin index after a batch extends both ends."""

from datastructures import GrowingHistogram, GrowingIntegerAxis


def main() raises:
    var h = GrowingHistogram[GrowingIntegerAxis](GrowingIntegerAxis(0, 2), 32)
    var saved = h.fill(1)
    var xs: List[Int] = [-4, 3, 1, 1, 2, -1]
    var change = h.fill_all[4](xs)
    print("new bins", change.prepended, change.appended)
    print("count at 1", h.at(saved.index + change.prepended))
