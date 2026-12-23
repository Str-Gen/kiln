"""B27 translated segment pairs, checked before and after each timed pass."""

from std.benchmark import black_box, keep
from std.sys import argv
from std.time import perf_counter_ns
from datastructures import IntPoint, SegmentHit, segment_intersection


@fieldwise_init
struct _Pair(Copyable, Movable):
    var a: IntPoint
    var b: IntPoint
    var c: IntPoint
    var d: IntPoint


def _pairs(n: Int, kind: Int, mut seed: UInt64) -> List[_Pair]:
    var pairs = List[_Pair](capacity=n)
    for i in range(n):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var left = Int(seed % 101) - 50
        var y = Int((seed >> 17) % 101) - 50
        var x = left + Int((seed >> 32) % 127)
        var a = IntPoint(left, y)
        var b = IntPoint(left + 100, y)
        var c = IntPoint(x, y - 1)
        var d = IntPoint(x, y + 1)
        if kind == 1:
            c.y = y
            d = IntPoint(x + 20, y)
        elif kind == 2 and i % 17 != 0:
            c.y = y + 1
            d.y = y + 2
        pairs.append(_Pair(a^, b^, c^, d^))
    return pairs^


@no_inline
def _intersect(pairs: List[_Pair], mut hits: List[SegmentHit]) raises:
    for p in pairs:
        hits.append(segment_intersection(p.a, p.b, p.c, p.d))


def _validate(
    pairs: List[_Pair], hits: List[SegmentHit], trace: Bool
) raises -> Int:
    comptime Wide = SIMD[DType.int128, 1]
    var total = 0
    for i in range(len(pairs)):
        ref p = pairs[i]
        ref h = hits[i]
        var x = p.c.x
        var y = p.a.y
        var end = min(p.b.x, p.d.x)
        var count = 0
        if p.c.y <= y <= p.d.y and x <= end:
            count = 1 + Int(end > x)
        if h.count != count:
            raise Error("wrong hit count")
        if count:
            var den = Wide(h.denominator)
            if den <= 0 or h.x != Wide(x) * den or h.y != Wide(y) * den:
                raise Error("wrong first endpoint")
            if count == 2 and (h.end.x != end or h.end.y != y):
                raise Error("wrong last endpoint")
        if trace:
            print(
                count,
                x if count else 0,
                y if count else 0,
                end if count == 2 else 0,
            )
        total += count
    return total


def main() raises:
    var trace = len(argv()) > 1 and argv()[1] == "--trace"
    var seed = UInt64(2701)
    for n in [0, 16, 4099, 65537]:
        for kind in range(3):
            for sample in range(-2, 9):
                var pairs = _pairs(n, kind, seed)
                var output = List[SegmentHit](capacity=n)
                _intersect(pairs, output)
                var expected = _validate(pairs, output, trace)
                if trace:
                    continue
                output.clear()
                var start = perf_counter_ns()
                _intersect(black_box(pairs), output)
                keep(output)
                var elapsed = perf_counter_ns() - start
                var count = _validate(pairs, output, False)
                if count != expected:
                    raise Error("inconsistent replays")
                if sample >= 0:
                    print(n, kind, sample, count, elapsed, sep=",")
