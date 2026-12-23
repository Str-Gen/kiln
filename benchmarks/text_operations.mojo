"""Byte transform workloads. Validate complete buffers before timing."""

from std.benchmark import black_box, keep
from std.sys import simd_width_of
from std.collections import ImmSpan
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    KMPMatcher,
    KMPPattern,
    ascii_starts_with_ignore_case,
    ascii_ends_with_ignore_case,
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


def _stream(
    mut matcher: KMPMatcher[UInt8], data: ImmSpan[UInt8, _], chunk: Int
) raises -> List[Int]:
    matcher.reset()
    var hits = List[Int]()
    for i in range(0, len(data), chunk):
        hits.extend(matcher.feed(data[i : min(i + chunk, len(data))]))
    return hits^


def _match[
    chunked: Bool
](n: Int, chunk: Int, mode: Int, label: StringSpan) raises:
    var data = List[UInt8]()
    var pattern = List[UInt8]()
    for i in range(n):
        data.append(UInt8(i % 2))
    if mode != 2:
        for i in range(15 if mode == 0 else 255):
            pattern.append(UInt8(i % 2))
        if mode == 1:
            pattern.append(2)
    var compiled = KMPPattern[UInt8](pattern)
    var matcher = KMPMatcher[UInt8](compiled.copy())
    var expected = List[Int]()
    if mode == 0:
        for i in range(0, n - 14, 2):
            expected.append(i)
    elif mode == 2:
        for i in range(n + 1):
            expected.append(i)
    assert_equal(compiled.find_all(data), expected)
    assert_equal(_stream(matcher, data, chunk), expected)
    var iterations = max(2, min(4096, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var bytes = black_box(Span(data))
            var hits: List[Int]
            comptime if chunked:
                hits = _stream(matcher, bytes, chunk)
            else:
                hits = compiled.find_all(bytes)
            keep(Span(hits))
            checksum += len(hits)
            if hits:
                checksum += hits[len(hits) // 2]
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "stream" if chunked else "whole",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def _compile(m: Int):
    var pattern = List[UInt8]()
    for i in range(m):
        pattern.append(UInt8(i % 2))
    var iterations = max(4, min(4096, 65536 // max(1, m)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var compiled = KMPPattern[UInt8](black_box(Span(pattern)))
            keep(Span(compiled._prefix))
            checksum += len(compiled)
        var elapsed = perf_counter_ns() - start
        report("compile", m, "setup", sample, iterations, elapsed, checksum)


def _edge[
    width: Int, suffix: Bool
](n: Int, miss: Int, label: StringSpan) raises:
    var iterations = max(2, min(4096, 262144 // n))
    var data = List[UInt8](capacity=(n + 1) * iterations)
    var keys = List[UInt8](capacity=n * iterations)
    for r in range(iterations):
        comptime if suffix:
            data.append(255)
        for i in range(n):
            var c = (i + 7 * r) % 26
            data.append(UInt8(65 + c))
            keys.append(UInt8(97 + c) if i != miss or r % 2 == 0 else UInt8(0))
        comptime if not suffix:
            data.append(255)

    def check(row: ImmSpan[UInt8, _], key: ImmSpan[UInt8, _]) -> Bool:
        comptime if suffix:
            return ascii_ends_with_ignore_case[width](row, key)
        else:
            return ascii_starts_with_ignore_case[width](row, key)

    for r in range(iterations):
        var row = Span(data)[r * (n + 1) : (r + 1) * (n + 1)]
        var key = Span(keys)[r * n : (r + 1) * n]
        assert_equal(check(row, key), miss < 0 or r % 2 == 0)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for r in range(iterations):
            var row = Span(data)[r * (n + 1) : (r + 1) * (n + 1)]
            var key = Span(keys)[r * n : (r + 1) * n]
            checksum += Int(check(black_box(row), black_box(key)))
        var elapsed = perf_counter_ns() - start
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
    for n in [1, 3, 16, 257, 4099]:
        comptime for reserve in [False, True]:
            _join[reserve](n, 0, 1, "empty")
            _join[reserve](n, 3, 1, "tiny")
            _join[reserve](n, 128, 0, "chunks")
            _join[reserve](n, 11, 7, "binary")
            _join[reserve](n, 1, 130, "long-gap")
    for m in [0, 15, 256, 4099]:
        _compile(m)
    for n in [17, 257, 4099, 65539]:
        comptime for chunked in [False, True]:
            _match[chunked](n, 1, 0, "cut-every")
            _match[chunked](n, 31, 0, "overlap")
            _match[chunked](n, 31, 1, "near-miss")
            _match[chunked](n, 4096, 1, "pages")
            _match[chunked](n, 31, 2, "boundaries")
    for n in [3, 31, 32, 33, 63, 64, 65, 257, 4099, 65539]:
        comptime for width in [1, simd_width_of[UInt8]()]:
            _edge[width, False](n, -1, "prefix")
            _edge[width, False](n, 0, "prefix-left")
            _edge[width, False](n, n - 1, "prefix-right")
            _edge[width, True](n, -1, "suffix")
            _edge[width, True](n, 0, "suffix-left")
            _edge[width, True](n, n - 1, "suffix-right")
