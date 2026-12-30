"""Link records by deadline and expose the best heap priority."""

from datastructures import IntrusiveTreap, TreapNode


def main() raises:
    var rows = [
        TreapNode(12, 4, String("build")),
        TreapNode(8, 2, String("test")),
        TreapNode(12, 1, String("lint")),
    ]
    var jobs = IntrusiveTreap(Span(rows))
    for slot in range(jobs.capacity()):
        jobs.insert(slot)
        var top = jobs.root().value()
        print(jobs.value(top), jobs.priority(top))
