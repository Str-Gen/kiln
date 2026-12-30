"""Time relinking on prebuilt intrusive lists and consume all record IDs."""
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import IntrusiveLists, ListNode
from value_timing import header


def _case[mode: Int](n: Int) raises:
    var rows = List[ListNode[Int]](capacity=n)
    for i in range(n):
        var key = i // 4
        comptime if mode == 3:
            key = (i * 109 + i // 37) % 257
        rows.append(ListNode(key))
    var v = IntrusiveLists(Span(rows), 2)
    var reps = max(1, 8192 // n)
    for sample in range(-2, 7):
        var elapsed = UInt64(0)
        var checksum = UInt64(0)
        for _ in range(reps):
            for i in range(n):
                comptime if mode == 2:
                    v.push_back(i % 2, i)
                elif mode == 5:
                    v.push_front(0, i)
                else:
                    v.push_back(0, i)
            comptime if mode == 6:
                v.rotate(0, n // 3)
            keep(v)
            var start = perf_counter_ns()
            comptime if mode == 0:
                v.reverse(0)
            elif mode == 1:
                v.rotate(0, n // 3)
            elif mode == 2:
                v.merge(0, 1)
            else:
                v.sort(0)
            keep(v)
            elapsed += UInt64(perf_counter_ns() - start)
            var hit = v.first(0)
            var h = UInt64(v.size(0))
            while hit:
                var j = hit.value()
                h = h * 257 + UInt64(j + 1)
                hit = v.after(0, j)
            checksum += h
            v.clear(0)
        keep(checksum)
        if sample >= 0:
            print(
                mode,
                n,
                1,
                sample,
                reps,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        comptime for mode in range(7):
            _case[mode](n)
