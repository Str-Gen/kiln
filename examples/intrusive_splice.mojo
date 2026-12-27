from std.collections import Span
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var records = [ListNode(8), ListNode(3), ListNode(5)]
    var lists = IntrusiveLists(Span(records), 2)
    for i in range(3):
        lists.push_back(0, i)
    lists.splice_before(1, None, 0, 1, 2)
    print(lists.size(0), lists.size(1))
    print(lists.value(lists.first(1).value()))
