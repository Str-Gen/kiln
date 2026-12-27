"""Edit caller-owned records while retaining the same backing storage."""
from std.benchmark import keep
from std.collections import Span
from datastructures import IntrusiveLists, IntrusiveQueue, ListNode, QueueNode
from value_timing import header, measure


def _run(n: Int) raises:
    var nodes = List[ListNode[Int, 2]](capacity=n)
    var jobs = List[QueueNode[Int]](capacity=n)
    for i in range(n):
        nodes.append(ListNode[Int, 2](i))
        jobs.append(QueueNode(i))
    var lists = IntrusiveLists(Span(nodes), 2)
    var q = IntrusiveQueue(Span(jobs))

    def insert_unlink() raises {mut lists, n} -> UInt64:
        for i in range(n):
            lists.push_back(0, i)
        keep(lists)
        var value = UInt64(lists.size(0))
        for parity in range(2):
            for i in range(parity, n, 2):
                lists.unlink(0, i)
        return value

    def splice() raises {mut lists, n} -> UInt64:
        for i in range(n):
            lists.push_back(0, i)
        for j in range(0, n, 7):
            lists.splice_before(1, None, 0, j, min(7, n - j))
        keep(lists)
        var value = UInt64(lists.last(1).value())
        lists.clear(1)
        return value

    def dual() raises {mut lists, n} -> UInt64:
        for i in range(n):
            lists.push_back[0](0, i)
            lists.push_front[1](0, i)
        keep(lists)
        var value = UInt64(lists.first[1](0).value() + lists.last[0](0).value())
        lists.clear[0](0)
        lists.clear[1](0)
        return value

    def queue() raises {mut q, n} -> UInt64:
        for i in range(n):
            q.push_back(i)
        keep(q)
        var result = UInt64(0)
        while len(q):
            result += UInt64(q.pop_front().value())
        return result

    for j in range(-2, 7):
        measure(0, n, 1, j, insert_unlink)
        measure(1, n, 1, j, splice)
        measure(2, n, 1, j, dual)
        measure(3, n, 1, j, queue)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
