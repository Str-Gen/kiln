"""Verified byte image transforms on strided source windows."""

from std.benchmark import keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import GrayView, equalize_histogram
from datastructures.bounds import upper_bound
from timing import header, report


def _bytes(count: Int, kind: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=count)
    for i in range(count):
        var b = (17 * i + 5 * kind + 3) % 251
        data.append(
            UInt8(17 if kind == 1 else ((b % 4) * 85 if kind == 2 else b))
        )
    return data^


def _measure(
    label: StringSpan,
    n: Int,
    variant: StringSpan,
    turns: Int,
    operation: Some[def(Int) raises -> Int],
) raises:
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            check += operation(i % 2)
        report(
            label, n, variant, sample, turns, perf_counter_ns() - start, check
        )


def _score(pixels: List[UInt8]) -> Int:
    keep(pixels)
    return len(pixels) + Int(pixels[0]) + Int(pixels[len(pixels) - 1])


def _equalize(n: Int, pad: Int, sign: Int, kind: Int, label: StringSpan) raises:
    var pitch = (n + 1 + pad) * sign
    var offset = 3 + (15 * (n + 1 + pad) if sign < 0 else 0)
    var data = _bytes(7 + 16 * (n + 1 + pad), kind)
    var src = GrayView(Span(data), n + 1, 16, stride=pitch, offset=offset)
    for v in range(2):
        var actual = equalize_histogram(src.window(v, 0, n, 16))
        assert_equal(len(actual), 16 * n)
        var ordered = List[UInt8]()
        for y in range(16):
            var p = offset + pitch * y + v
            ordered.extend(data[p : p + n])
        sort(ordered)
        for y in range(16):
            for x in range(n):
                var rank = upper_bound(
                    ordered, data[offset + pitch * y + v + x]
                )
                assert_equal(actual[y * n + x], UInt8(255 * rank // (16 * n)))

    def apply(v: Int) raises {src, n} -> Int:
        return _score(equalize_histogram(src.window(v, 0, n, 16)))

    _measure(label, n, "scalar", max(2, min(512, 262144 // (16 * n))), apply)


def main() raises:
    header()
    for n in [1, 16, 128, 1024, 16384]:
        _equalize(n, 0, 1, 0, "equalize-ramp")
        _equalize(n, 31, 1, 1, "equalize-flat")
        _equalize(n, 257, -1, 2, "equalize-four")
