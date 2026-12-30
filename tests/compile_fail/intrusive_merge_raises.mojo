"""Reject throwing comparisons before any partial relinking."""
from datastructures import IntrusiveLists, ListNode


def before(a: Int, b: Int) raises -> Bool:
    if a == b:
        raise Error("tie")
    return a < b


def main() raises:
    var rows = [ListNode(1), ListNode(1)]
    var view = IntrusiveLists(Span(rows), 2)
    view.push_back(0, 0)
    view.push_back(1, 1)
    view.merge(0, 1, less=before)
