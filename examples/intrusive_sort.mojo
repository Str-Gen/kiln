"""Sort borrowed records by priority, retaining the original tie order."""
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var rows = [ListNode(8), ListNode(4), ListNode(8), ListNode(6)]
    var jobs = IntrusiveLists(Span(rows))
    for i in range(4):
        jobs.push_back(0, i)

    def urgent(a: Int, b: Int) -> Bool:
        return a > b

    jobs.sort(0, less=urgent)
    var p = jobs.first(0)
    while p:
        var i = p.value()
        print(i, jobs.value(i))
        p = jobs.after(0, i)
