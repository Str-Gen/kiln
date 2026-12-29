"""Visit a stable priority band by slot, without copying job names."""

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
    for slot in jobs.equal_range(2):
        print(jobs.value(slot))
    print("first later slot", jobs.upper_bound(2))
