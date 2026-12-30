"""Compile greedy counts and collect original byte ranges on unaligned data."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal
from datastructures import ByteRegex
from value_timing import header, measure


def _case(n: Int, mode: Int) raises:
    var input = List[UInt8](length=n + 1, fill=33)
    var step = 9 if mode == 2 else 257
    var seq = StringSpan("WaRnWaRn").as_bytes()
    if mode == 0:
        seq = StringSpan("warnwarn").as_bytes()
    if mode != 3:
        for i in range(0, n, step):
            for j in range(min(8, n - i)):
                input[1 + i + j] = seq[j]
    var data = ImmSpan(input)[1:]
    var pattern = StringSpan("\\b(?:warn){1,2}\\b")
    var fold = mode != 0
    var rx = ByteRegex(pattern, ignore_case=fold, state_limit=64)

    def build() raises {pattern, fold} -> UInt64:
        var value = ByteRegex(pattern, ignore_case=fold, state_limit=64)
        keep(value)
        return UInt64(value.group_count() + 1)

    def query() raises {rx, data, n} -> UInt64:
        var results = rx.find_all(data[: black_box(n)])
        var h = UInt64(0)
        for hit in results:
            h = (h * 257 + UInt64(hit.start + 1)) * 257 + UInt64(hit.stop + 1)
        return h

    if mode == 3:
        assert_equal(len(rx.find_all(data)), 0)
    else:
        var tail = n % step
        assert_equal(
            len(rx.find_all(data)), n // step + Int(tail == 4 or tail >= 8)
        )
    var reps = max(1, 8192 // n)
    for sample in range(-2, 7):
        if n == 17 and mode < 2:
            measure(10 + mode, n, 1, sample, build, repetitions=256)
        measure(mode, n, 1, sample, query, repetitions=reps)


def main() raises:
    header()
    for n in [17, 257, 4099, 65539]:
        for mode in range(4):
            _case(n, mode)
