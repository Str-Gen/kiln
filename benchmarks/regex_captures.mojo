"""Detached regex matches and output. Time construction separately."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import ByteRegex, ByteRange
from value_timing import header, measure


def _mix(h: UInt64, b: ByteRange) -> UInt64:
    return (h * 257 + UInt64(b.start + 1)) * 257 + UInt64(b.stop + 1)


def _case(n: Int, pattern: Int) raises:
    var input = List[UInt8](length=n + 1, fill=120)
    var period = 7 if pattern == 0 else 4093
    var seq = StringSpan("abccxax").as_bytes()
    if pattern != 2:
        for i in range(n):
            if i % period < len(seq):
                input[i + 1] = seq[i % period]
    var data = ImmSpan(input)[1:]
    var expr = StringSpan("a(b)?(c*)")
    var rx = ByteRegex(expr)
    var fmt = StringSpan("$2$$$1").as_bytes()

    def build() raises {expr} -> UInt64:
        var compiled = ByteRegex(expr)
        keep(compiled)
        return UInt64(compiled.group_count())

    def plain() raises {rx, data, n} -> UInt64:
        var results = rx.find_all(data[: black_box(n)])
        var h = UInt64(0)
        for hit in results:
            h = _mix(h, hit)
        return h

    def captures() raises {rx, data, n} -> UInt64:
        var results = rx.capture_all(data[: black_box(n)])
        var h = UInt64(0)
        for hit in results:
            h = _mix(h, hit.whole())
            comptime for g in range(1, 3):
                if case .some(span) = hit.group(g):
                    h = _mix(h, span)
                else:
                    h *= 257 * 257
        return h

    def expand() raises {rx, data, n, fmt} -> UInt64:
        var output = rx.replace_groups(data[: black_box(n)], fmt)
        var h = UInt64(0)
        for c in output:
            h = h * 257 + UInt64(c)
        return h

    assert_equal(rx.group_count(), 2)
    var reps = max(2, 4096 // n)
    for sample in range(-2, 7):
        if pattern == 0 and n == 17:
            measure(0, n, 1, sample, build, repetitions=256)
        measure(10 * pattern + 1, n, 1, sample, plain, repetitions=reps)
        measure(10 * pattern + 2, n, 1, sample, captures, repetitions=reps)
        measure(10 * pattern + 3, n, 1, sample, expand, repetitions=reps)


def main() raises:
    header()
    for n in [17, 257, 4099, 65539]:
        for pattern in range(3):
            _case(n, pattern)
