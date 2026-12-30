"""Remove a slot, use its successor and reinsert without changing the owner."""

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
    var following = jobs.unlink(2)
    if following:
        print(jobs.value(following.value()))
    jobs.value(2) += " all"
    jobs.insert(2)
    for i in jobs.equal_range(12):
        print(jobs.value(i))
    jobs.clear()
    print(len(jobs))
