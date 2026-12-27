from std.collections import Span
from datastructures import IntrusiveQueue, QueueNode


def main() raises:
    var jobs = [QueueNode(String("load")), QueueNode(String("save"))]
    var pending = IntrusiveQueue(Span(jobs))
    pending.push_back(1)
    pending.push_front(0)
    while len(pending):
        var i = pending.pop_front().value()
        print(pending.value(i))
