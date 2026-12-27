"""Time the construction and traversal of borrowed range adapters."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import (
    JoinedView,
    StridedView,
    sliced_view,
    map_keys,
    map_values,
)
from value_timing import header, measure


def _case(n: Int) raises:
    var a = List[Int](capacity=n)
    var b = List[Int](capacity=n)
    var rows = List[Tuple[Int, Int]](capacity=n)
    for i in range(n):
        a.append((17 * i + 53) % 1009)
        b.append((37 * i + 47) % 2047)
        rows.append((a[i], b[i]))

    def join() raises {a, b, n} -> UInt64:
        var view = JoinedView(ImmSpan(a)[: n // 3], ImmSpan(b)[n // 3 :])
        var total = UInt64(0)
        for x in view:
            total += UInt64(x)
        keep(total)
        return total

    def parts() raises {a, b, n} -> UInt64:
        var view = JoinedView(ImmSpan(a)[: n // 3], ImmSpan(b)[n // 3 :])
        var x, y = view.segments()
        var total = UInt64(0)
        for v in x:
            total += UInt64(v)
        for v in y:
            total += UInt64(v)
        keep(total)
        return total

    def slice() raises {a} -> UInt64:
        var v = StridedView(ImmSpan(a), 2).reversed()
        var part = sliced_view(v, len(v) // 4, len(v))
        var total = UInt64(0)
        for x in part:
            total += UInt64(x)
        keep(total)
        return total

    def keys() raises {rows} -> UInt64:
        var total = UInt64(0)
        for x in map_keys(ImmSpan(rows)):
            total += UInt64(x)
        keep(total)
        return total

    def vals() raises {rows} -> UInt64:
        var total = UInt64(0)
        for x in map_values(ImmSpan(rows)):
            total += UInt64(x)
        keep(total)
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, join)
        measure(0, n, 2, j, parts)
        measure(1, n, 1, j, slice)
        measure(2, n, 1, j, keys)
        measure(3, n, 1, j, vals)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
