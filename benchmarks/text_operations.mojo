"""Byte transform workloads. Validate complete buffers before timing."""

from std.benchmark import black_box, keep
from std.sys import simd_width_of
from std.collections import ImmSpan
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    ascii_lower,
    ascii_lower_inplace,
    ascii_upper,
    ascii_upper_inplace,
    join_bytes,
)
from timing import header, report


def _case[
    width: Int, upper: Bool, copy_out: Bool
](n: Int, label: StringSpan) raises:
    var iterations = max(2, min(4096, 262144 // n))
    var source = List[UInt8](capacity=(n + 1) * iterations)
    var state = UInt64(20261222)
    for r in range(iterations):
        source.append(177)
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            var value = UInt8(state >> 56)
            comptime if upper:
                value = UInt8(32 + (i + r) % 95)
            source.append(value)
    var table = List[UInt8]()
    for i in range(256):
        table.append(UInt8(i))
    var small = String.ascii_lowercase.as_bytes()
    var large = String.ascii_uppercase.as_bytes()
    for i in range(26):
        comptime if upper:
            table[Int(small[i])] = large[i]
        else:
            table[Int(large[i])] = small[i]

    var data = source.copy()
    for i in range(1, len(data), n + 1):
        var window = Span(data)[i : i + n]
        comptime if copy_out:
            var output: List[UInt8]
            comptime if upper:
                output = ascii_upper[width](window)
            else:
                output = ascii_lower[width](window)
            assert_equal(len(output), n)
            for j in range(n):
                assert_equal(output[j], table[Int(source[i + j])])
                assert_equal(window[j], source[i + j])
        else:
            comptime if upper:
                ascii_upper_inplace[width](window)
            else:
                ascii_lower_inplace[width](window)
            for j in range(n):
                assert_equal(window[j], table[Int(source[i + j])])
        assert_equal(data[i - 1], 177)

    for sample in range(-2, 7):
        data.clear()
        data.extend(Span(source))
        var checksum = 0
        var begin = perf_counter_ns()
        for i in range(1, len(data), n + 1):
            var window = black_box(Span(data)[i : i + n])
            comptime if copy_out:
                var output: List[UInt8]
                comptime if upper:
                    output = ascii_upper[width](window)
                else:
                    output = ascii_lower[width](window)
                keep(Span(output))
                checksum += Int(output[n // 2])
            else:
                comptime if upper:
                    ascii_upper_inplace[width](window)
                else:
                    ascii_lower_inplace[width](window)
                keep(window)
                checksum += Int(window[n // 2])
        var elapsed = perf_counter_ns() - begin
        report(
            label,
            n,
            "scalar" if width == 1 else "native",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def _concatenate(
    fields: ImmSpan[List[UInt8], _], separator: ImmSpan[UInt8, _]
) -> List[UInt8]:
    var result = List[UInt8]()
    for i in range(len(fields)):
        if i:
            result.extend(separator)
        result.extend(Span(fields[i]))
    return result^


def _join[reserve: Bool](n: Int, size: Int, gap: Int, label: StringSpan) raises:
    var fields = List[List[UInt8]](capacity=n)
    for i in range(n):
        var field = List[UInt8](capacity=size)
        for j in range(size):
            field.append(UInt8((i * 17 + j * 31) % 256))
        fields.append(field^)
    var separator = List[UInt8]()
    for i in range(gap):
        separator.append(UInt8((i * 7) % 256))
    var expected = _concatenate(fields, separator)
    var packed = join_bytes(fields, separator)
    assert_equal(packed, expected)
    assert_equal(packed.capacity(), n * size + (n - 1) * gap)
    var iterations = max(2, min(4096, 524288 // (n + len(expected))))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var data = black_box(Span(fields))
            var sep = black_box(Span(separator))
            var output: List[UInt8]
            comptime if reserve:
                output = join_bytes(data, sep)
            else:
                output = _concatenate(data, sep)
            keep(Span(output))
            checksum += len(output)
            if output:
                checksum += Int(output[len(output) // 2])
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "scalar" if reserve else "grow",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def main() raises:
    header()
    for n in [3, 17, 31, 32, 33, 63, 64, 65, 257, 4099, 65539, 1048579]:
        comptime for width in [1, simd_width_of[UInt8]()]:
            _case[width, False, False](n, "lower-bytes")
            _case[width, False, True](n, "copy-lower")
            _case[width, True, False](n, "upper-ascii")
            _case[width, True, True](n, "copy-upper")
    for n in [1, 3, 16, 257, 4099]:
        comptime for reserve in [False, True]:
            _join[reserve](n, 0, 1, "empty")
            _join[reserve](n, 3, 1, "tiny")
            _join[reserve](n, 128, 0, "chunks")
            _join[reserve](n, 11, 7, "binary")
            _join[reserve](n, 1, 130, "long-gap")
