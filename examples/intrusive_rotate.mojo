"""Advance a round-robin work list without detaching its records."""
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var rows = [ListNode(100), ListNode(200), ListNode(300)]
    var jobs = IntrusiveLists(Span(rows))
    for i in range(3):
        jobs.push_back(0, i)
    for _ in range(5):
        print(jobs.value(jobs.first(0).value()))
        jobs.rotate(0, -1)
