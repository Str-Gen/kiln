"""Time removals and limit changes on prepared recency orders."""
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import LRUCache, WeightedLRUCache
from value_timing import header

comptime _Count = LRUCache[Int, Int]
comptime _Weight = WeightedLRUCache[Int, Int]


def _fold(h: UInt64, key: Int, value: Int, weight: UInt64) -> UInt64:
    return ((h * 257 + UInt64(key + 1)) * 257 + UInt64(value)) * 257 + weight


def _case[mode: Int](n: Int) raises:
    var reps = max(1, 2048 // n)
    for sample in range(-2, 7):
        var elapsed = UInt64(0)
        var checksum = UInt64(0)
        for _ in range(reps):
            var a = _Count(n)
            var b = _Weight(UInt64(4 * n))
            for i in range(n):
                comptime if mode < 3:
                    _ = a.put(i, 11 * i + 5)
                else:
                    var w = i % 5
                    comptime if mode == 4:
                        w = Int(i == n - 1)
                    _ = b.put(i, 11 * i + 5, UInt64(w))
            var h = UInt64(0)
            comptime if mode < 3:
                keep(a)
                var start = perf_counter_ns()
                comptime if mode == 2:
                    var victims = a.set_capacity(n // 2)
                    keep(a)
                    keep(victims)
                    elapsed += UInt64(perf_counter_ns() - start)
                    for e in victims^:
                        h = _fold(h, e.key, e.value, 1)
                else:
                    for j in range(n):
                        var x: Optional[_Count.Entry]
                        comptime if mode == 0:
                            x = a.remove(n - 1 - j)
                        else:
                            x = a.pop_lru()
                        h = _fold(h, x.value().key, x.value().value, 1)
                    keep(h)
                    keep(a)
                    elapsed += UInt64(perf_counter_ns() - start)
                h = h * 257 + UInt64(len(a))
                for k in a.keys():
                    h = _fold(h, k, a.peek(k), 1)
            else:
                var budget = UInt64(n)
                comptime if mode == 4:
                    budget = 0
                elif mode == 5:
                    budget = UInt64.max
                keep(b)
                var start = perf_counter_ns()
                var victims = b.set_budget(budget)
                keep(b)
                keep(victims)
                elapsed += UInt64(perf_counter_ns() - start)
                for e in victims^:
                    h = _fold(h, e.key, e.value, e.weight)
                h = h * 257 + b.weight()
                for k in b.keys():
                    h = _fold(h, k, b.peek(k), b.weight_of(k))
            checksum += h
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
