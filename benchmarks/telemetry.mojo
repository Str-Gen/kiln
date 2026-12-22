"""End-to-end telemetry ingestion with reset and construction separated."""

from std.benchmark import keep, black_box
from std.testing import assert_equal, assert_true
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import TelemetryReader, TelemetryEvent, TelemetryStatus
from timing import header, report


def _fixture(n: Int, mixed: Bool, variant: Int) -> String:
    var text = String()
    for i in range(n):
        var k = i + variant
        var mode = k % 17 if mixed else 5
        if mode == 0:
            text.write("bad,5")
        elif mode == 1:
            text.write("1,3x")
        elif mode == 2:
            text.write("4|5")
        elif mode == 3:
            text.write("1,1e999")
        elif mode == 4:
            text.write("99999999999999999999999999")
        else:
            text.write(k % 43 - 21, ".25,", (3 * k) % 29 - 14, ".5")
        text.write("\r\n" if k % 5 == 0 else "\n")
    return text^


def _stream(
    mut reader: TelemetryReader,
    chunk: Int,
    data: ImmSpan[UInt8, _],
    emit: Some[def(TelemetryEvent)],
) raises:
    for i in range(0, len(data), chunk):
        reader.feed(data[i : i + min(chunk, len(data) - i)], emit)
    reader.finish(emit)


def _validate(
    n: Int, mixed: Bool, variant: Int, chunk: Int, text: StringSpan
) raises:
    var reader = TelemetryReader(24)
    var events = List[TelemetryEvent]()

    def collect(row: TelemetryEvent) {mut events}:
        events.append(row)

    _stream(reader, chunk, text.as_bytes(), collect)
    assert_equal(len(events), n)
    var status = [
        TelemetryStatus.invalid_number,
        TelemetryStatus.trailing_data,
        TelemetryStatus.expected_comma,
        TelemetryStatus.out_of_range,
        TelemetryStatus.too_long,
        TelemetryStatus.accepted,
    ]
    var error_at = [0, 3, 1, 2, 24]
    var start = 0
    var rows = text.split("\n")
    var count = 0
    var sx = Float64(0)
    var sy = Float64(0)
    var sxx = Float64(0)
    var syy = Float64(0)
    for i in range(n):
        var k = i + variant
        var kind = min(k % 17, 5) if mixed else 5
        var row = events[i]
        assert_equal(row.status, status[kind])
        assert_equal(row.start, start)
        var end = start + rows[i].byte_length() + 1
        assert_equal(row.next, end)
        assert_equal(row.offset, start + error_at[kind] if kind < 5 else end)
        if kind == 5:
            var u = k % 43 - 21
            var v = (3 * k) % 29 - 14
            var x = Float64(u) + (-0.25 if u < 0 else 0.25)
            var y = Float64(v) + (-0.5 if v < 0 else 0.5)
            assert_equal(row.x, x)
            assert_equal(row.y, y)
            sx += x
            sxx += x * x
            sy += y
            syy += y * y
            count += 1
        else:
            assert_equal(row.x + row.y, Float64(0))
        start = end
    assert_equal(start, text.byte_length())
    var (left, right) = reader.moments()
    assert_equal(left.count(), count)
    assert_equal(right.count(), count)
    var size = Float64(count)
    assert_true(abs(left.mean() - sx / size) < 1e-11)
    assert_true(abs(right.mean() - sy / size) < 1e-11)
    assert_true(
        abs(
            left.population_variance()
            - (sxx / size - (sx / size) * (sx / size))
        )
        < 1e-10
    )
    assert_true(
        abs(
            right.population_variance()
            - (syy / size - (sy / size) * (sy / size))
        )
        < 1e-10
    )


@inline(.never)
def _run(
    mut reader: TelemetryReader, chunk: Int, text: StringSpan
) raises -> Int:
    var check = 0

    def accept(row: TelemetryEvent) {mut check}:
        check += row.start + row.next + row.offset + Int(4 * (row.x + row.y))

    _stream(reader, chunk, text.as_bytes(), accept)
    var (a, b) = reader.moments()
    keep(a)
    keep(b)
    return check + a.count() + b.count()


def _bench(n: Int, mixed: Bool, chunk: Int, label: StringSpan) raises:
    var data = List[String]()
    for variant in range(2):
        var text = _fixture(n, mixed, variant)
        _validate(n, mixed, variant, chunk, text)
        data.append(text^)
    var turns = max(2, 8192 // n)
    var reader = TelemetryReader(24)
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            reader.reset()
            check += _run(reader, chunk, black_box(StringSpan(data[i % 2])))
        report(
            label, n, "scalar", sample, turns, perf_counter_ns() - start, check
        )
        check = 0
        start = perf_counter_ns()
        for i in range(turns):
            var fresh = TelemetryReader(24)
            check += _run(fresh, chunk, black_box(StringSpan(data[i % 2])))
        report(
            label, n, "rebuild", sample, turns, perf_counter_ns() - start, check
        )


def main() raises:
    header()
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(4096):
            var reader = TelemetryReader(black_box(24 + i % 2))
            keep(reader)
            check += reader.consumed()
        report(
            "telemetry-setup",
            24,
            "construct",
            sample,
            4096,
            perf_counter_ns() - start,
            check,
        )
    for n in [8, 256, 4096]:
        _bench(n, False, 1, "telemetry-clean-1")
        _bench(n, False, 31, "telemetry-clean-31")
        _bench(n, False, 4096, "telemetry-clean-4096")
        _bench(n, True, 1, "telemetry-mixed-1")
        _bench(n, True, 31, "telemetry-mixed-31")
        _bench(n, True, 4096, "telemetry-mixed-4096")
