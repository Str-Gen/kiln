"""Batch models, split invariance and recovery for telemetry."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import bitcast
from std.collections import ImmSpan
from datastructures import (
    TelemetryReader,
    TelemetryEvent,
    TelemetryError,
    TelemetryStatus,
    RunningStats,
)


def _events(
    data: ImmSpan[UInt8, _], cut: Int, limit: Int
) raises -> Tuple[List[TelemetryEvent], RunningStats, RunningStats]:
    var reader = TelemetryReader(limit)
    var events = List[TelemetryEvent]()

    def collect(row: TelemetryEvent) {mut events}:
        events.append(row)

    reader.feed(data[:cut], collect)
    assert_equal(reader.consumed(), cut)
    assert_true(reader.buffered() <= limit)
    reader.feed(data[:0], collect)
    reader.feed(data[cut:], collect)
    reader.finish(collect)
    reader.finish(collect)
    assert_equal(reader.consumed(), len(data))
    assert_equal(reader.buffered(), 0)
    var (x, y) = reader.moments()
    return (events^, x^, y^)


def _check(stats: RunningStats, data: List[Float64]) raises:
    assert_equal(stats.count(), len(data))
    var total = Float64(0)
    for x in data:
        total += x
    var mean = total / Float64(len(data))
    var m2 = Float64(0)
    for x in data:
        m2 += (x - mean) * (x - mean)
    var variance = m2 / Float64(len(data))
    assert_true(abs(stats.mean() - mean) <= 1e-12 * max(1.0, abs(mean)))
    assert_true(
        abs(stats.population_variance() - variance)
        <= 1e-12 * max(1.0, variance)
    )


def test_telemetry_every_batch_split() raises:
    var text = String("-0,3.5\n")
    for k in range(41):
        text.write(k - 19, ".25,", k % 17, "e-1\n")
    text.write("17,-2")
    var xs = List[Float64]()
    var ys = List[Float64]()
    for row in text.split("\n"):
        var parts = row.split(",")
        xs.append(atof(parts[0]))
        ys.append(atof(parts[1]))
    var data = text.as_bytes()
    for cut in range(len(data) + 1):
        var (rows, x, y) = _events(data, cut, 24)
        assert_equal(len(rows), len(xs))
        var previous = 0
        for i in range(len(xs)):
            var row = rows[i]
            assert_equal(row.status, TelemetryStatus.accepted)
            assert_equal(row.start, previous)
            assert_equal(row.offset, row.next)
            assert_equal(bitcast[.uint64](row.x), bitcast[.uint64](xs[i]))
            assert_equal(bitcast[.uint64](row.y), bitcast[.uint64](ys[i]))
            previous = row.next
        assert_equal(previous, len(data))
        _check(x, xs)
        _check(y, ys)


def test_telemetry_recovery_every_split() raises:
    var data = StringSpan(
        "\n1,2\r\n1,\n3|5\n1e999,3\n4,2!\n123456789,2\n7,5"
    ).as_bytes()
    var expected = [
        TelemetryStatus.invalid_number,
        TelemetryStatus.accepted,
        TelemetryStatus.invalid_number,
        TelemetryStatus.expected_comma,
        TelemetryStatus.out_of_range,
        TelemetryStatus.trailing_data,
        TelemetryStatus.too_long,
        TelemetryStatus.accepted,
    ]
    var starts = [0, 1, 6, 9, 13, 21, 26, 38, 41]
    var offsets = [0, 6, 8, 10, 13, 24, 34, 41]
    for cut in range(len(data) + 1):
        var (rows, x, y) = _events(data, cut, 8)
        assert_equal(len(rows), len(expected))
        for i in range(len(rows)):
            assert_equal(rows[i].status, expected[i])
            assert_equal(rows[i].offset, offsets[i])
            assert_equal(rows[i].start, starts[i])
            assert_equal(rows[i].next, starts[i + 1])
        assert_equal(x.count(), 2)
        assert_equal(y.count(), 2)
        assert_equal(x.mean(), Float64(4))
        assert_equal(y.mean(), Float64(3.5))


def test_atomic_moments_and_snapshots() raises:
    var reader = TelemetryReader(16)
    var rows = List[TelemetryEvent]()

    def collect(row: TelemetryEvent) {mut rows}:
        rows.append(row)

    reader.feed(StringSpan("1,1\n9,1e308\n1e308,2\n3,").as_bytes(), collect)
    var copy = reader.copy()
    reader.feed(StringSpan("7\n").as_bytes(), collect)
    reader.finish(collect)
    assert_equal(len(rows), 4)
    for i in [1, 2]:
        assert_equal(rows[i].status, TelemetryStatus.moment_failure)
        assert_equal(rows[i].x, Float64(0))
        assert_equal(rows[i].y, Float64(0))
    assert_equal(rows[1].offset, 6)
    assert_equal(rows[2].offset, 12)
    var (x, y) = reader.moments()
    assert_equal(x.count(), 2)
    assert_equal(y.count(), 2)
    assert_equal(x.mean(), Float64(2))
    assert_equal(y.mean(), Float64(4))
    copy.feed(StringSpan("9").as_bytes(), collect)
    copy.finish(collect)
    assert_equal(copy.moments()[1].mean(), Float64(5))
    with assert_raises(error=TelemetryError.finished):
        reader.feed(StringSpan("").as_bytes(), collect)
    reader.reset()
    assert_equal(reader.consumed(), 0)
    assert_equal(reader.moments()[0].count(), 0)
    assert_equal(x.count(), 2)
    reader.finish(collect)
    assert_equal(len(rows), 5)


def test_telemetry_limits() raises:
    with assert_raises(error=TelemetryError.invalid_limit):
        _ = TelemetryReader(-1)
    var data = StringSpan("1,2\n\n").as_bytes()
    var (events, x, y) = _events(data, 0, 0)
    assert_equal(events[0].status, TelemetryStatus.too_long)
    assert_equal(events[1].status, TelemetryStatus.invalid_number)
    assert_equal(x.count() + y.count(), 0)
    var payload = String("2") * 12345 + "\n3,4\n5,6\r"
    var (rows, u, v) = _events(payload.as_bytes(), 8191, 4)
    assert_equal(len(rows), 3)
    assert_equal(rows[0].offset, 4)
    assert_equal(rows[0].next, 12346)
    assert_equal(rows[1].status, TelemetryStatus.accepted)
    assert_equal(rows[2].status, TelemetryStatus.trailing_data)
    assert_equal(u.count() + v.count(), 2)


def test_telemetry_many_boundaries_and_retained_bytes() raises:
    var text = String("\n") * 8191 + "-4,9\r\n1,2\r\n"
    var bytes = text.as_bytes()
    var (events, x, y) = _events(bytes, 0, 4)
    assert_equal(len(events), 8193)
    for i in range(8191):
        assert_equal(events[i].offset, i)
        assert_equal(events[i].next, i + 1)
        assert_equal(events[i].status, TelemetryStatus.invalid_number)
    assert_equal(events[8191].status, TelemetryStatus.too_long)
    assert_equal(events[8191].offset, 8195)
    assert_equal(x.mean(), Float64(1))
    assert_equal(y.mean(), Float64(2))
    var reader = TelemetryReader(4)
    var exact = List[TelemetryEvent]()

    def collect(row: TelemetryEvent) {mut exact}:
        exact.append(row)

    for j in range(len(bytes)):
        reader.feed(bytes[j : j + 1], collect)
        assert_true(reader.buffered() <= 4)
    reader.finish(collect)
    assert_equal(len(exact), len(events))
    for j in range(len(events)):
        assert_equal(exact[j].status, events[j].status)
        assert_equal(exact[j].offset, events[j].offset)
        assert_equal(exact[j].next, events[j].next)


def test_telemetry_offset_limit_and_byte_ownership() raises:
    var input: List[UInt8] = [49, 44, 55]
    var reader = TelemetryReader(3)
    # Synthesize a complete prefix to exercise the last three Int offsets.
    reader._lines._consumed = Int.max - 3
    reader._start = Int.max - 3
    var rows = List[TelemetryEvent]()

    def collect(row: TelemetryEvent) {mut rows}:
        rows.append(row)

    with assert_raises(error=TelemetryError.offset_overflow):
        reader.feed(StringSpan("1,7\n").as_bytes(), collect)
    assert_equal(reader.consumed(), Int.max - 3)
    assert_equal(len(rows), 0)
    reader.feed(input, collect)
    input[0] = 255
    assert_equal(reader.consumed(), Int.max)
    reader.finish(collect)
    assert_equal(len(rows), 1)
    assert_equal(rows[0].x, Float64(1))
    assert_equal(rows[0].next, Int.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
