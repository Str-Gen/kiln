"""Check full URI components before timing byte and delimiter workloads."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import percent_encode, percent_decode
from timing import header, report


def _input(n: Int, mode: Int) -> List[UInt8]:
    var state = UInt64(20261222)
    var plain = StringSpan("AZby.._-90~").as_bytes()
    var mixed = StringSpan("a+b/c:~?name=2 &x=%25").as_bytes()
    var data = List[UInt8](capacity=n)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var sample = Int(state >> 56)
        if mode == 0:
            data.append(plain[sample % len(plain)])
        elif mode == 1:
            data.append(mixed[sample % len(mixed)])
        else:
            data.append(UInt8(sample))
    return data^


def _verify(raw: ImmSpan[UInt8, _], encoded: ImmSpan[UInt8, _]) raises:
    var j = 0
    for c in raw:
        var safe = (
            (48 <= c and c <= 57)
            or (65 <= c and c <= 90)
            or (97 <= c and c <= 122)
            or c == 45
            or c == 46
            or c == 95
            or c == 126
        )
        if safe:
            assert_equal(encoded[j], c)
            j += 1
        else:
            assert_equal(encoded[j], 37)
            var pair = String(from_utf8=encoded[j + 1 : j + 3])
            assert_equal(atol(pair, 16), Int(c))
            assert_equal(pair.upper(), pair)
            j += 3
    assert_equal(j, len(encoded))
    var decoded = percent_decode(encoded)
    assert_equal(Span(decoded) == raw, True)


def _percent[encode: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var raw = _input(n, mode)
    var encoded = percent_encode(raw)
    _verify(raw, encoded)
    var iterations = max(2, min(4096, 65536 // max(1, n)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var result: List[UInt8]
            comptime if encode:
                result = percent_encode(black_box(Span(raw)))
            else:
                result = percent_decode(black_box(Span(encoded)))
            keep(Span(result))
            checksum += len(result)
            if result:
                checksum += Int(result[len(result) // 2])
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [0, 1, 15, 32, 257, 4099, 65537]:
        _percent[True](n, 0, "encode-plain")
        _percent[False](n, 0, "decode-plain")
        _percent[True](n, 1, "encode-mixed")
        _percent[False](n, 1, "decode-mixed")
        _percent[True](n, 2, "encode-binary")
        _percent[False](n, 2, "decode-binary")
