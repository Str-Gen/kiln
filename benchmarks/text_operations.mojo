"""Byte transform workloads. Validate complete buffers before timing."""

from std.benchmark import black_box, keep
from std.sys import simd_width_of
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    ascii_lower,
    ascii_lower_inplace,
    ascii_upper,
    ascii_upper_inplace,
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


def main() raises:
    header()
    for n in [3, 17, 31, 32, 33, 63, 64, 65, 257, 4099, 65539, 1048579]:
        comptime for width in [1, simd_width_of[UInt8]()]:
            _case[width, False, False](n, "lower-bytes")
            _case[width, False, True](n, "copy-lower")
            _case[width, True, False](n, "upper-ascii")
            _case[width, True, True](n, "copy-upper")
