"""Time typed segments, traversal and selection over integer records."""
from std.benchmark import keep
from datastructures import VariantCollection, on_segment
from value_timing import header, measure

comptime Rows = VariantCollection[Int, Int64, Int32]


def _fill(n: Int) -> Rows:
    var rows = Rows()
    var u = UInt64(20261227)
    for _ in range(n):
        u = u * 6364136223846793005 + 1442695040888963407
        var x = Int((u >> 32) % 997)
        if u % 3 == 0:
            rows.append[0](x)
        elif u % 3 == 1:
            rows.append[1](Int64(x))
        else:
            rows.append[2](Int32(x))
    return rows^


def _case(n: Int) raises:
    var rows = _fill(n)

    def fill() raises {n} -> UInt64:
        var c = _fill(n)
        keep(c)
        return UInt64(len(c))

    def middle() raises {rows} -> UInt64:
        var s = UInt64(0)
        for v in rows.segment[1]():
            s += UInt64(v)
        keep(s)
        return s

    def direct() raises {rows} -> UInt64:
        var s = UInt64(0)
        for v in rows.segment[0]():
            s += UInt64(v)
        for v in rows.segment[1]():
            s += UInt64(v)
        for v in rows.segment[2]():
            s += UInt64(v)
        return s

    def visit() raises {rows} -> UInt64:
        var a = UInt64(0)
        var b = UInt64(0)
        var c = UInt64(0)

        def first(x: Int) {mut a}:
            a += UInt64(x)

        def second(x: Int64) {mut b}:
            b += UInt64(x)

        def third(x: Int32) {mut c}:
            c += UInt64(x)

        rows.visit(on_segment(first), on_segment(second), on_segment(third))
        return a + b + c

    def retain() raises {rows} -> UInt64:
        var result = Rows()
        for v in rows.segment[0]():
            if v % 5 >= 2:
                result.append[0](v)
        for v in rows.segment[1]():
            if v % 5 >= 2:
                result.append[1](v)
        for v in rows.segment[2]():
            if v % 5 >= 2:
                result.append[2](v)
        keep(result)
        return UInt64(len(result))

    def erase() raises {rows} -> UInt64:
        var result = rows.copy()
        _ = result.remove_if(
            on_segment(lambda (x: Int) -> Bool: x % 5 < 2),
            on_segment(lambda (x: Int64) -> Bool: x % 5 < 2),
            on_segment(lambda (x: Int32) -> Bool: x % 5 < 2),
        )
        keep(result)
        return UInt64(len(result))

    for j in range(-2, 7):
        measure(0, n, 1, j, fill)
        measure(1, n, 1, j, middle)
        measure(2, n, 0, j, direct)
        measure(2, n, 1, j, visit)
        measure(3, n, 0, j, retain)
        measure(3, n, 1, j, erase)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
