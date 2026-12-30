"""Scan a half-open deadline interval and select by rank."""

from datastructures import TreapNode, IntrusiveTreap


def main() raises:
    var rows = [
        TreapNode(12, 4, String("build")),
        TreapNode(8, 2, String("test")),
        TreapNode(12, 1, String("lint")),
    ]
    var jobs = IntrusiveTreap(Span(rows))
    for i in [2, 1, 0]:
        jobs.insert(i)
    for slot in jobs.between(8, 13):
        print(jobs.rank(slot), jobs.value(slot))
    print(jobs.count(12), jobs.value(jobs.nth(1).value()))
