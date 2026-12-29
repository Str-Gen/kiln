"""Drain completed jobs through the successor returned by unlink."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [
        AVLNode(2, String("build")),
        AVLNode(1, String("fetch")),
        AVLNode(2, String("test")),
        AVLNode(3, String("publish")),
    ]
    var jobs = IntrusiveAVL(Span(rows))
    for i in range(jobs.capacity()):
        jobs.insert(i)
    var slot = jobs.first()
    while slot and jobs.key(slot.value()) <= 2:
        print("done", jobs.value(slot.value()))
        slot = jobs.unlink(slot.value())
    print(len(jobs), "pending")
    jobs.clear()
    print("still stored", jobs.value(0))
