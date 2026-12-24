"""Owned replacement, with setup included or an already compiled pattern."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import replace_bytes, BoyerMoorePattern


def _sample[
    compiled: Bool
](
    a: ImmSpan[UInt8, _],
    b: ImmSpan[UInt8, _],
    c: ImmSpan[UInt8, _],
    p: BoyerMoorePattern,
    mode: Int,
    sample: Int,
) raises:
    var n = len(a)
    var reps = max(3, 65536 // n)
    comptime for width in [1, 8, 16, 32, 64]:
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            var out: List[UInt8]
            comptime if compiled:
                out = replace_bytes[width](black_box(a), p, c)
            else:
                out = replace_bytes[width](black_box(a), b, c)
            keep(out)
            checksum += UInt64(len(out))
            if len(out):
                checksum += UInt64(out[0]) + UInt64(out[len(out) - 1])
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                mode + 4 * Int(compiled),
                width,
                sample,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def main() raises:
    print("n,mode,width,sample,ns,checksum")
    for n in [7, 31, 97, 1025, 65539]:
        for mode in range(4):
            var a = List[UInt8](length=n + 1, fill=120)
            var b = List[UInt8]()
            var c = List[UInt8]()
            if mode == 0:
                b.append(44)
                c.append(33)
                for i in range(0, n, 7):
                    a[i + 1] = 44
            elif mode == 1:
                b.extend(StringSpan("aba").as_bytes())
                c.extend(StringSpan("ababa").as_bytes())
                var row = StringSpan("ababa.").as_bytes()
                for i in range(n):
                    a[i + 1] = row[i % 6]
            elif mode == 2:
                for i in range(17):
                    b.append(UInt8(i + 1))
                c.append(1)
                c.append(254)
                for i in range(3, n - 16, 127):
                    for j in range(17):
                        a[i + j + 1] = b[j]
            else:
                b = List[UInt8](length=65, fill=120)
            var p = BoyerMoorePattern(b)
            for sample in range(-2, 7):
                _sample[False](Span(a)[1:], b, c, p, mode, sample)
                _sample[True](Span(a)[1:], b, c, p, mode, sample)
