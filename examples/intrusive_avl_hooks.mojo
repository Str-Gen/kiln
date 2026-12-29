"""Bind a fixed record array for indexing without transferring the records."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [AVLNode(7, String("build")), AVLNode(4, String("test"))]
    var jobs = IntrusiveAVL(Span(rows))
    print(len(jobs), jobs.capacity())
    jobs.value(0) += " docs"
    print(jobs.key(0), jobs.value(0))
    _ = jobs^
    print(rows[0].bound(), rows[0].value)
