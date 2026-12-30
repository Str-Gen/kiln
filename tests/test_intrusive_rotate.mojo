"""Match Deque.rotate where defined and model both signed limits."""
from std.collections import Deque
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntrusiveLists, ListNode, HookError
from list_hook_model import check_links


def test_deque_rotation() raises:
    for n in range(1, 98):
        var rows = List[ListNode[Int, 2]]()
        var ids = List[Int]()
        var queue = Deque[Int](capacity=n + 3)
        for i in range(n):
            rows.append(ListNode[Int, 2](i * 3))
            ids.append(i)
            queue.append(i)
        var v = IntrusiveLists(Span(rows), 2)
        for i in range(n):
            v.push_back(1, i)
            v.push_back[1](0, i)
        for amount in range(-n - 1, n + 2):
            queue.rotate(amount)
            v.rotate[1](0, amount)
            var expect = List[Int]()
            for i in range(n):
                expect.append(queue[i])
            check_links[1](v, 0, expect)
            check_links[0](v, 1, ids)
            assert_equal(v.value(expect[0]), expect[0] * 3)
        v.rotate(1)
        var last = ids.pop()
        ids.insert(0, last)
        check_links[0](v, 1, ids)


def test_modular_extremes() raises:
    var records = List[ListNode[Int]]()
    for i in range(129):
        records.append(ListNode(i))
    for n in range(130):
        var v = IntrusiveLists(Span(records)[:n])
        var ids = List[Int]()
        for j in range(n):
            ids.append(j)
            v.push_back(0, j)
        for amount in [Int.min, Int.max, 1, Int.min + 1, -1, 0, Int.max - 1]:
            v.rotate(0, amount)
            if n:
                var left = (-(amount + 1) % n + 1) % n if amount < 0 else (
                    n - amount % n
                ) % n
                var next = List[Int]()
                for i in range(n):
                    next.append(ids[(left + i) % n])
                ids = next^
            check_links[0](v, 0, ids)
        with assert_raises(error=HookError.invalid_group):
            v.rotate(-1, Int.min)
        with assert_raises(error=HookError.invalid_group):
            v.rotate(1, 0)
        check_links[0](v, 0, ids)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
