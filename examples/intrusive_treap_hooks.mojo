"""Claim a fixed job table without moving its payloads."""

from datastructures import TreapNode, IntrusiveTreap


def main() raises:
    var jobs = [
        TreapNode(12, 3, String("build")),
        TreapNode(8, 2, String("test")),
    ]
    var index = IntrusiveTreap(Span(jobs))
    index.value(1) += " release"
    print(index.capacity(), len(index), index.key(1), index.priority(1))
    _ = index^
    print(jobs[1].value, jobs[1].bound())
