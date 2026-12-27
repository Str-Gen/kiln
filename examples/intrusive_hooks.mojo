from std.collections import Span
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var records = [ListNode[Int, 2](9), ListNode[Int, 2](4)]
    var lists = IntrusiveLists(Span(records))
    for i in range(2):
        lists.push_back[0](0, i)
        lists.push_front[1](0, i)
    print(lists.first[0](0).value(), lists.first[1](0).value())
    lists.unlink[1](0, 1)
    print(lists.size[0](0), lists.size[1](0))
