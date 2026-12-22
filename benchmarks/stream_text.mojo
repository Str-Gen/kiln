"""Streaming text validation with chunk and construction costs."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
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
