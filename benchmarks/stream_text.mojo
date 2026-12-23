"""Streaming text validation with chunk and construction costs."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    LineRecord,
    LineReader,
    LineEnding,
    UTF8Index,
    utf8_to_utf16,
    utf16_to_utf8,
    TranscodeStatus,
    TranscodeResult,
    UTF8Validator,
)
from timing import header, report


def _bytes(n: Int, mode: Int, v: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=4 * n + 3)
    for i in range(n):
        var kind = (i + v) % 4
        if mode == 0 or kind == 0:
            data.append(UInt8((i + v) % 128))
        elif kind == 1:
            data.extend([194, 162])
        elif kind == 2:
            data.extend([226, 130, 172])
        else:
            data.extend([240, 144, 141, 136])
    if mode == 2:
        if v:
            data.extend([240, 144])
        else:
            data.extend([237, 160, 128])
    return data^


def _pinned(data: ImmSpan[UInt8, _]) -> Int:
    try:
        var text = StringSpan(from_utf8=data)
        return text.count_codepoints()
    except e:
        return -e.valid_up_to() - 1


def _validate[chunk: Int](data: ImmSpan[UInt8, _]) -> Int:
    var validator = UTF8Validator()
    try:
        comptime if chunk == 0:
            validator.feed(data)
        else:
            for start in range(0, len(data), chunk):
                validator.feed(data[start : min(len(data), start + chunk)])
        validator.finish()
    except:
        return -validator.valid_up_to() - 1
    return validator.scalar_count()


def _validation(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[UInt8]]()
    for v in range(2):
        var data = _bytes(n, mode, v)
        var prefix = len(data) - (2 if v else 3)
        var expected = n if mode != 2 else -prefix - 1
        assert_equal(_pinned(data), expected)
        comptime for chunk in [0, 1, 7]:
            assert_equal(_validate[chunk](data), expected)
        inputs.append(data^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for chunk in [0, 1, 7, -1]:
        comptime name = "scalar" if chunk == 0 else "single" if chunk == 1 else "seven" if chunk == 7 else "pinned"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                var data = black_box(inputs[i % 2][:])
                comptime if chunk < 0:
                    check += _pinned(data)
                else:
                    check += _validate[chunk](data)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _encode[
    wide: Bool, paged: Bool
](
    src8: List[UInt8],
    src16: List[UInt16],
    mut out8: List[UInt8],
    mut out16: List[UInt16],
) raises -> Int:
    var start = 0
    var used = 0
    while True:
        var status: TranscodeResult
        comptime if wide:
            var dst = out16[
                used : min(len(out16), used + 5)
            ] if paged else out16[used:]
            status = utf8_to_utf16(src8, dst, start)
        else:
            var dst = out8[used : min(len(out8), used + 5)] if paged else out8[
                used:
            ]
            status = utf16_to_utf8(src16, dst, start)
        start = status.next
        used += status.written
        if status.status == TranscodeStatus.complete:
            break
        if not status.written or status.status != TranscodeStatus.output_full:
            raise "transcode did not advance"
    comptime if wide:
        keep(out16)
        return (
            used + Int(out16[0]) + Int(out16[used // 2]) + Int(out16[used - 1])
        )
    else:
        keep(out8)
        return used + Int(out8[0]) + Int(out8[used // 2]) + Int(out8[used - 1])


def _encoding[wide: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[UInt8]]()
    var units = List[List[UInt16]]()
    var out8 = List[UInt8](length=4 * n, fill=0)
    var out16 = List[UInt16](length=2 * n, fill=0)
    for v in range(2):
        var data = _bytes(n, mode, v)
        var seq = List[UInt16]()
        for cp in StringSpan(from_utf8=data[:]).codepoints():
            var code = Int(cp)
            if code < 65536:
                seq.append(UInt16(code))
            else:
                seq.append(UInt16(0xD800 + (code - 65536) // 1024))
                seq.append(UInt16(0xDC00 + code % 1024))
        comptime for paged in [False, True]:
            _ = _encode[wide, paged](data, seq, out8, out16)
            comptime if wide:
                for i in range(len(seq)):
                    assert_equal(out16[i], seq[i])
            else:
                for i in range(len(data)):
                    assert_equal(out8[i], data[i])
        inputs.append(data^)
        units.append(seq^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for method in [0, 1, 2]:
        comptime name = "scalar" if method == 0 else "reuse" if method == 1 else "paged"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for i in range(turns):
                ref data = inputs[i % 2]
                ref seq = units[i % 2]
                keep(data)
                keep(seq)
                comptime if method == 0:
                    comptime if wide:
                        var fresh = List[UInt16](length=len(data), fill=0)
                        check += _encode[True, False](data, seq, out8, fresh)
                    else:
                        var fresh = List[UInt8](length=3 * len(seq), fill=0)
                        check += _encode[False, False](data, seq, fresh, out16)
                else:
                    check += _encode[wide, method == 2](data, seq, out8, out16)
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _lookup(n: Int, mode: Int, label: StringSpan) raises:
    var data = _bytes(n, mode, 0)
    var text = StringSpan(from_utf8=data[:])
    var one = UTF8Index(data, 1)
    var sampled = UTF8Index(data, 32)
    var sparse = UTF8Index(data, 256)
    var at = 0
    var i = 0
    for cp in text.codepoints():
        assert_equal(one.byte_offset(i), at)
        assert_equal(sampled.byte_offset(i), at)
        assert_equal(sparse.byte_offset(i), at)
        assert_equal(one.scalar(i), cp.to_u32())
        assert_equal(sampled.scalar(i), cp.to_u32())
        assert_equal(sparse.scalar(i), cp.to_u32())
        at += chr(Int(cp)).byte_length()
        i += 1
    assert_equal(at, len(data))
    var probes = List[Int]()
    var state = UInt64(20261222)
    var count = max(32, min(4096, 1048576 // n))
    for _ in range(count):
        state = state * 6364136223846793005 + 1442695040888963407
        probes.append(Int(state >> 32) % n)
    comptime for method in [0, 1, 2, 3]:
        comptime name = "scalar" if method == 0 else "dense" if method == 1 else "sparse" if method == 2 else "pinned"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for query in probes:
                var k = black_box(query)
                comptime if method == 0:
                    check += Int(sampled.scalar(k))
                elif method == 1:
                    check += Int(one.scalar(k))
                elif method == 2:
                    check += Int(sparse.scalar(k))
                else:
                    for cp in text[codepoint=k].codepoints():
                        check += Int(cp)
            report(
                label, n, name, sample, count, perf_counter_ns() - start, check
            )
    var other = _bytes(n, mode, 1)
    var turns = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for j in range(turns):
            var view = Span(data) if j % 2 == 0 else Span(other)
            var index = UTF8Index(black_box(view))
            keep(index)
            check += len(index) + index.sample_count()
        report(
            label,
            n,
            "construct",
            sample,
            turns,
            perf_counter_ns() - start,
            check,
        )


def _read_lines[chunk: Int](data: ImmSpan[UInt8, _]) raises -> Int:
    var score = 0
    var reader = LineReader()

    def consume(line: LineRecord) {mut score}:
        keep(line.data)
        score += line.start + len(line.data) + 1
        if line.data:
            score += Int(line.data[0])
        if line.ending == LineEnding.crlf:
            score += 23
        elif line.ending == LineEnding.cr:
            score += 13
        elif line.ending == LineEnding.lf:
            score += 10

    comptime if chunk == 0:
        reader.feed(data, consume)
    else:
        for i in range(0, len(data), chunk):
            reader.feed(data[i : min(i + chunk, len(data))], consume)
    reader.finish(consume)
    return score


def _lines(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[UInt8]]()
    for v in range(2):
        var data = List[UInt8]()
        for i in range(n):
            var k = (i + v) % 17
            if mode == 1 and (k == 0 or k == 6):
                data.append(13)
            elif mode == 1 and (k == 1 or k == 13):
                data.append(10)
            elif mode == 2:
                data.append(UInt8(13 if k % 2 == 0 else 10))
            else:
                data.append(UInt8(65 + k))
        var lines = StringSpan(from_utf8=data[:]).splitlines(keepends=True)
        var at = 0
        var expected = 0
        for line in lines:
            var bytes = line.as_bytes()
            var end = len(bytes)
            var term = 0
            if bytes[end - 1] == 10:
                term += 10
                end -= 1
            if end and bytes[end - 1] == 13:
                term += 13
                end -= 1
            expected += at + end + 1 + term
            if end:
                expected += Int(bytes[0])
            at += len(bytes)
        assert_equal(at, n)
        if data[n - 1] == 13 or data[n - 1] == 10:
            expected += n + 1
        comptime for chunk in [0, 1, 31]:
            assert_equal(_read_lines[chunk](data), expected)
        inputs.append(data^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for chunk in [0, 1, 31]:
        comptime name = "scalar" if chunk == 0 else "single" if chunk == 1 else "chunk"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                check += _read_lines[chunk](black_box(inputs[j % 2][:]))
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _validation(n, 0, "utf8-ascii")
        _validation(n, 1, "utf8-mixed")
        _validation(n, 2, "utf8-bad")
    for n in [1, 17, 257, 4097, 65539]:
        _encoding[True](n, 0, "encode16-ascii")
        _encoding[False](n, 0, "encode8-ascii")
        _encoding[True](n, 1, "encode16-mixed")
        _encoding[False](n, 1, "encode8-mixed")
    for n in [1, 17, 257, 4097, 65539]:
        _lookup(n, 0, "lookup-ascii")
        _lookup(n, 1, "lookup-mixed")

    for n in [1, 17, 257, 4097, 65539]:
        _lines(n, 0, "lines-long")
        _lines(n, 1, "lines-mixed")
        _lines(n, 2, "lines-empty")
