"""Compile per search or reuse a compiled byte pattern."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.sys import simd_width_of
from std.testing import assert_equal
from datastructures import HorspoolPattern, KMPPattern
from timing import header, measure


@inline(.never)
def _run[w: Int](p: HorspoolPattern, a: ImmSpan[UInt8, _]) -> Int:
    return p.find_first[w](a).or_else(-1)


def _case(
    a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _], label: StringSpan, text: Bool
) raises:
    var n = len(a)
    var it = max(2, min(4096, 524288 // n))
    var p = HorspoolPattern(b)
    var k = KMPPattern[UInt8](b)
    var expected = k.find_first(a).or_else(-1)
    comptime for w in [1, simd_width_of[UInt8]()]:
        assert_equal(_run[w](p, a), expected)

        def reuse(i: Int) {a, p} -> Int:
            return _run[w](p, black_box(a))

        def once(i: Int) {a, b} -> Int:
            return _run[w](HorspoolPattern(black_box(b)), black_box(a))

        measure(label, n, "reuse" if w == 1 else "vector", it, reuse)
        measure(label, n, "once" if w == 1 else "once-vector", it, once)

    def kmp(i: Int) {a, k} -> Int:
        return k.find_first(black_box(a)).or_else(-1)

    measure(label, n, "kmp", it, kmp)
    if text:
        var data = String(from_utf8=a)
        var needle = String(from_utf8=b)
        var s = StringSpan(data)
        var t = StringSpan(needle)
        assert_equal(s.find(t).or_else(-1), expected)

        def standard(i: Int) {s, t} -> Int:
            return black_box(s).find(t).or_else(-1)

        measure(label, n, "stdlib", it, standard)


def main() raises:
    header()
    var prose = StringSpan(
        "The last ferry crossed the bay before dusk. A light appeared in the"
        " window of the station. "
    ).as_bytes()
    var query = StringSpan("the window of the old inn").as_bytes()
    for n in [129, 4099, 262147]:
        for mode in range(4):
            var a = List[UInt8]()
            var b = List[UInt8]()
            var state = UInt64(20261221)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var x = UInt8(97)
                if mode == 0:
                    x = UInt8(state >> 56)
                elif mode == 1:
                    x = prose[i % len(prose)]
                elif mode == 3 and i % 97 == 0:
                    x = 98
                a.append(x)
            if mode == 0:
                b.extend(Span(a)[n - 33 :])
            elif mode == 1:
                b.extend(query)
            else:
                b.append(99)
                for _ in range(96):
                    b.append(97)
            _case(
                a, b, ["random", "text", "repeat", "periodic"][mode], mode != 0
            )
