"""Separate pattern preparation, first match and all overlapping matches."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import BoyerMoorePattern, KMPPattern


def _build(needle: ImmSpan[UInt8, _], sample: Int):
    var m = len(needle)
    var reps = max(64, 65536 // max(m, 16))
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var plan = BoyerMoorePattern(black_box(needle))
        keep(plan)
        checksum += UInt64(len(plan))
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            m, 8, 1, sample, Float64(elapsed) / Float64(reps), checksum, sep=","
        )


def _sample[
    all_hits: Bool
](
    a: ImmSpan[UInt8, _],
    p: BoyerMoorePattern,
    k: KMPPattern[UInt8],
    mode: Int,
    sample: Int,
):
    var n = len(a)
    var reps = max(3, 65536 // n)
    comptime if not all_hits:
        if mode == 3 and n >= 129:
            reps = 2048
    comptime for width in [0, 1, 8, 16, 32, 64]:
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            comptime if all_hits:
                var hits: List[Int]
                comptime if width == 0:
                    hits = k.find_all(black_box(a))
                else:
                    hits = p.find_all[width](black_box(a))
                keep(hits)
                checksum += UInt64(len(hits))
                if len(hits):
                    checksum += UInt64(hits[0] + hits[len(hits) - 1])
            else:
                var first: Optional[Int]
                comptime if width == 0:
                    first = k.find_first(black_box(a))
                else:
                    first = p.find_first[width](black_box(a))
                checksum += UInt64(1 + first.or_else(-1))
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                mode + 4 * Int(all_hits),
                width,
                sample,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def main():
    print("n,mode,width,sample,ns,checksum")
    for m in [1, 7, 32, 129, 513]:
        var needle = List[UInt8]()
        for j in range(m):
            needle.append(UInt8(1 + (j * 53) % 241))
        for sample in range(-2, 7):
            _build(needle, sample)
    for n in [7, 31, 97, 1025, 65539]:
        for mode in range(4):
            var data = List[UInt8](length=n + 1, fill=97)
            var needle = List[UInt8]()
            if mode == 0:
                needle.append(120)
                data[n] = 120
            elif mode == 1:
                needle.extend(StringSpan("aaaaaab").as_bytes())
            elif mode == 2:
                for j in range(32):
                    needle.append(UInt8(1 + (j * 53) % 241))
                data = List[UInt8](length=n + 1, fill=255)
                if n >= 32:
                    for j in range(32):
                        data[1 + n - 32 + j] = needle[j]
            else:
                needle = List[UInt8](length=129, fill=97)
            var p = BoyerMoorePattern(needle)
            var k = KMPPattern[UInt8](needle)
            for sample in range(-2, 7):
                _sample[False](Span(data)[1:], p, k, mode, sample)
                _sample[True](Span(data)[1:], p, k, mode, sample)
