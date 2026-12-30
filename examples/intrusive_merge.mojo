"""Merge two sorted work queues with destination priority on ties."""
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var rows = [ListNode(1), ListNode(3), ListNode(1), ListNode(2)]
    var v = IntrusiveLists(Span(rows), 2)
    for i in range(4):
        v.push_back(i // 2, i)
    v.merge(0, 1)
    var pos = v.first(0)
    while pos:
        var i = pos.value()
        print(i, v.value(i))
        pos = v.after(0, i)
