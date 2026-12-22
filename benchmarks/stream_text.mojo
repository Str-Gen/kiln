"""Streaming text validation with chunk and construction costs."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _validation(n, 0, "utf8-ascii")
        _validation(n, 1, "utf8-mixed")
        _validation(n, 2, "utf8-bad")
