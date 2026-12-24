"""Separate construction and prepared singly linked list operations."""
from std.benchmark import keep, black_box
from std.time import perf_counter_ns
from datastructures import ForwardList
from timing import header, report


def _build(n: Int, reserve: Bool) raises -> ForwardList[Int]:
    var out = ForwardList[Int]()
    if reserve:
        out.reserve_slots(n + 1)
    for i in range(n, 0, -1):
        _ = out.push_front(i)
    return out^


def _run[mode: Int](n: Int) raises:
    var q = _build(n, True)
    var head = q.before_begin()
    var anchor = head.copy()
    for _ in range(n // 2 + 1):
        anchor = q.next(anchor).value().copy()
    var reps = max(2, 4096 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(reps):
            comptime if mode < 2:
                var copy = _build(black_box(n), mode == 1)
                keep(copy)
                var p = copy.next(copy.before_begin()).value().copy()
                checksum += len(copy) + copy[p]
            elif mode == 2:
                for value in q:
                    checksum += value
            elif mode == 5:
                var p = black_box(head).copy()
                for _ in range(n):
                    p = q.next(p).value().copy()
                    checksum += q[p]
            elif mode == 3:
                for i in range(n):
                    _ = q.push_front(i + 1)
                    keep(q)
                    checksum += q.pop_front()
            else:
                for _ in range(n):
                    q.splice_after(anchor, head)
                    keep(q)
                    comptime if mode == 6:
                        checksum += q.value_after(anchor)
                    else:
                        checksum += q[q.next(anchor).value()]
                    q.splice_after(head, anchor)
            keep(q)
        var elapsed = perf_counter_ns() - start
        report(String(mode), n, "0", sample, reps, elapsed, checksum)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        comptime for mode in range(7):
            _run[mode](n)
