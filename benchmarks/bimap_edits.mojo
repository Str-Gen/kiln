"""Time edits of prebuilt relations. Verify both owners after the clock."""
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import BiMap
from value_timing import header


def _identity(x: Int) -> UInt64:
    return UInt64(x)


comptime _Map = BiMap[Int, Int, _identity, _identity]


def _digest(b: _Map, n: Int) raises -> UInt64:
    var h = UInt64(len(b))
    for k in range(2 * n):
        if b.contains_left(k):
            var r = b.right_for(k)
            h = h * 257 + UInt64(r + 1)
            h = h * 257 + UInt64(b.left_for(r) + 1)
    return h


def _case[mode: Int](n: Int) raises:
    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        var elapsed = UInt64(0)
        var checksum = UInt64(0)
        for _ in range(reps):
            var a = _Map()
            var b = _Map()
            for i in range(n):
                _ = a.insert(i, n - 1 - i)
                comptime if mode == 4 or mode == 5:
                    if mode == 5 or i % 2 == 0:
                        _ = b.insert(i, 2 * n - 1 - i)
            keep(a)
            keep(b)
            var h = UInt64(0)
            var start = perf_counter_ns()
            comptime if mode == 0:
                for i in range(n):
                    var row: Optional[Tuple[Int, Int]]
                    if i % 2 == 0:
                        row = a.extract_left(i)
                    else:
                        row = a.extract_right(n - 1 - i)
                    h = h * 257 + UInt64(row.value()[0] + 1)
                    h = h * 257 + UInt64(row.value()[1] + 1)
            elif mode == 1:
                for i in range(n):
                    h += UInt64(a.replace_pair(i, n + i, 2 * n - 1 - i))
            elif mode == 2:
                for i in range(n):
                    h += UInt64(a.swap_partners(i, (i + 1) % n))
            else:
                h = UInt64(b.merge(a))
            keep(a)
            keep(b)
            keep(h)
            elapsed += UInt64(perf_counter_ns() - start)
            checksum += h * 257 + _digest(a, n) * 31 + _digest(b, n)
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
        comptime for mode in range(6):
            _case[mode](n)
