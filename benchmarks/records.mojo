"""Check complete mixed-endian rows before measuring publication or reads."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import EndianError, RecordCursor, RecordWriter
from timing import header, report


def _encode(
    mut cursor: RecordCursor,
    dest: MutSpan[UInt8, _],
    r: Int,
    payload: ImmSpan[UInt8, _],
) raises EndianError:
    def stage(mut w: RecordWriter) raises EndianError {r, payload}:
        w.write[.uint16, .big](UInt16(17 * r + 42))
        w.write[.int32, .little, bits=24](Int32(r - 2000))
        w.write[.uint64, .big](UInt64(5000000000 * r + 34))
        w.write_payload[.little](payload)
        w.write[.uint16, .big](0x55CC)

    cursor.write_record(dest, stage)


def _decode(
    mut cursor: RecordCursor, data: ImmSpan[UInt8, _]
) raises EndianError -> Int:
    def trial(mut c: RecordCursor) raises EndianError {data} -> Int:
        var tag = c.read[.uint16, .big](data)
        var diff = c.read[.int32, .little, bits=24](data)
        var key = c.read[.uint64, .big](data)
        var bytes = c.read_payload[.little](data)
        var mark = c.read[.uint16, .big](data)
        var mid = Int(bytes[len(bytes) // 2]) if len(bytes) else 0
        return (
            Int(tag)
            + Int(diff)
            + Int(key & 0xFFFFFF)
            + len(bytes)
            + mid
            + Int(mark)
        )

    return cursor.read_record[Int](trial)


def _bytes(n: Int) -> List[UInt8]:
    var payload = List[UInt8](capacity=n)
    for i in range(n):
        payload.append(UInt8(i * 7 + 3))
    return payload^


def _rejected(
    dest: MutSpan[UInt8, _], r: Int, payload: ImmSpan[UInt8, _]
) -> Bool:
    var cursor = RecordCursor()
    try:
        _encode(cursor, dest, r, payload)
    except err:
        return err == EndianError.out_of_bounds and cursor.position() == 0
    return False


def _append(mut data: List[UInt8], value: Int, n: Int, big: Bool):
    for i in range(n):
        var offset = n - 1 - i if big else i
        data.append(UInt8(value >> (8 * offset)))


def _record[mode: Int](n: Int, label: StringSpan) raises:
    var width = 19 + n
    var rows = max(2, min(2048, 131072 // width))
    var payload = _bytes(n)
    var source = List[UInt8]()
    for r in range(rows):
        _append(source, 17 * r + 42, 2, True)
        _append(source, r - 2000, 3, False)
        _append(source, 5000000000 * r + 34, 8, True)
        _append(source, n, 4, False)
        source.extend(Span(payload))
        _append(source, 0x55CC, 2, True)
    var data = List[UInt8](length=len(source), fill=239)
    var before = data.copy()
    for r in range(rows):
        var dest = Span(data)[r * width : (r + 1) * width - 1]
        assert_true(_rejected(dest, r, payload))
    assert_equal(data, before)
    var read = RecordCursor()
    var write = RecordCursor()
    for r in range(rows):
        _encode(write, data, r, payload)
        var mid = Int(payload[n // 2]) if n else 0
        assert_equal(
            _decode(read, source),
            17 * r
            + 42
            + r
            - 2000
            + ((5000000000 * r + 34) & 0xFFFFFF)
            + n
            + mid
            + 0x55CC,
        )
        assert_equal(read.position(), (r + 1) * width)
        assert_equal(write.position(), read.position())
    assert_equal(data, source)
    for sample in range(-2, 7):
        data.clear()
        data.extend(Span(before))
        var checksum = 0
        var start = perf_counter_ns()
        for r in range(rows):
            var cursor = RecordCursor()
            var pos = r * width
            comptime if mode == 0:
                var row = black_box(Span(source)[pos : pos + width])
                checksum += _decode(cursor, row)
            elif mode == 1:
                var row = black_box(Span(data)[pos : pos + width])
                _encode(cursor, row, r, black_box(Span(payload)))
                keep(row)
                checksum += (
                    cursor.position() + Int(row[1]) + Int(row[width - 1])
                )
            else:
                var row = black_box(Span(data)[pos : pos + width - 1])
                checksum += Int(_rejected(row, r, black_box(Span(payload))))
                keep(row)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, rows, elapsed, checksum)


def main() raises:
    header()
    for n in [0, 3, 31, 255, 4099, 65539]:
        _record[0](n, "decode")
        _record[1](n, "publish")
        _record[2](n, "reject")
