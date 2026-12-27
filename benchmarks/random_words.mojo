"""Fill a counter stream or eight seeded stateful streams with reusable buffers."""
from std.benchmark import keep
from std.collections import Span
from std.math import iota
from datastructures import SplitMix64, Xoshiro256
from timing import header, measure


def _case[w: Int](n: Int):
    comptime W = SIMD[.uint64, w]
    comptime F = SIMD[.float64, w]
    var words = List[UInt64](length=n, fill=0)
    var rows = List[W](length=n, fill=W(0))
    var values = List[F](length=n, fill=F(0))
    var reps = max(1, 4096 // n)
    var label = String(w)

    def split(rep: Int) {mut words, n} -> Int:
        var e = SplitMix64(UInt64(1 + rep))
        e.fill[w](Span(words))
        keep(words)
        return Int(words[n - 1] >> 40)

    def pp(rep: Int) {mut rows, n} -> Int:
        var check = 0
        for base in range(0, 8, w):
            var e = Xoshiro256[w](iota[.uint64, w](UInt64(1 + rep + base)))
            e.fill_pp(Span(rows))
            keep(rows)
            check += Int((rows[n - 1] >> 40).reduce_add())
        return check

    def ss(rep: Int) {mut rows, n} -> Int:
        var check = 0
        for base in range(0, 8, w):
            var e = Xoshiro256[w](iota[.uint64, w](UInt64(1 + rep + base)))
            e.fill_ss(Span(rows))
            keep(rows)
            check += Int((rows[n - 1] >> 40).reduce_add())
        return check

    def sample(rep: Int) {mut values, n} -> Int:
        var check = 0
        for base in range(0, 8, w):
            var e = Xoshiro256[w](iota[.uint64, w](UInt64(1 + rep + base)))
            e.fill_double(Span(values))
            keep(values)
            check += Int(
                (values[n - 1] * 16777216).cast[DType.uint64]().reduce_add()
            )
        return check

    measure("splitmix", n, label, reps, split)
    measure("pp", n, label, reps, pp)
    measure("ss", n, label, reps, ss)
    measure("double", n, label, reps, sample)


def main():
    header()
    for n in [13, 65, 257, 1027, 4099]:
        comptime for w in [1, 2, 4, 8]:
            _case[w](n)
