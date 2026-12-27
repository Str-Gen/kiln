from std.collections import Span
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var tasks = [ListNode(String("mail")), ListNode(String("index"))]
    var ready = IntrusiveLists(Span(tasks))
    ready.push_back(0, 0)
    ready.push_front(0, 1)
    var pos = ready.first(0)
    while pos:
        var i = pos.value()
        print(ready.value(i))
        pos = ready.after(0, i)
