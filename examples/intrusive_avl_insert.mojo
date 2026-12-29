"""Schedule equal priorities in arrival order while storage stays put."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [
        AVLNode(2, String("build")),
        AVLNode(1, String("fetch")),
        AVLNode(2, String("test")),
    ]
    var jobs = IntrusiveAVL(Span(rows))
    for slot in [2, 1, 0]:
        jobs.insert(slot)
    var slot = jobs.first()
    while slot:
        var i = slot.value()
        print(jobs.key(i), jobs.value(i))
        slot = jobs.after(i)
