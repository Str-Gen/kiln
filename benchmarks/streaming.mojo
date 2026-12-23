"""Streaming costs on borrowed offset spans and owned outputs."""

from std.benchmark import keep, black_box
from std.testing import assert_equal
from std.collections import ImmSpan, MutSpan
from std.time import perf_counter_ns
from datastructures import (
    ByteSet,
    compact_masked,
    dot_product,
    IntSum,
    segmented_inclusive_scan,
)
from timing import header, report


def _flags(i: Int, state: UInt64, mode: Int) -> UInt8:
    if mode == 1:
        return 2
    if mode == 2:
        return 128 if i % 31 == 30 else 0
    if mode == 3:
        return (
            UInt8(state >> 56) if (state & 1) == 0 and state >> 62 == 0 else 0
        )
    return 0


def _data(n: Int, mode: Int) -> Tuple[List[Int], List[UInt8]]:
    var state = UInt64(20261222)
    var a = List[Int](capacity=n + 2)
    var b = List[UInt8](capacity=n + 2)
    for i in range(n + 2):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Int(state >> 48) - 32768)
        b.append(_flags(i, state, mode))
    return (a^, b^)


def _iterations(n: Int) -> Int:
    return max(2, min(4096, 524288 // n))


@inline(.never)
def _prefix[
    width: Int
](a: ImmSpan[Int, _], b: ImmSpan[UInt8, _]) raises -> List[Int]:
    return segmented_inclusive_scan[IntSum, width](a, b, 9)


def _segment[
    width: Int
](
    a: ImmSpan[Int, _],
    b: ImmSpan[UInt8, _],
    label: StringSpan,
    name: StringSpan,
) raises:
    var n = len(a) - 2
    for start in range(1, 3):
        var check = _prefix[width](a[start : start + n], b[start : start + n])
        assert_equal(len(check), n)
        var acc = 9
        for i in range(n):
            if b[start + i] != 0:
                acc = 9
            acc += a[start + i]
            assert_equal(check[i], acc)
    var iterations = _iterations(n)
    for sample in range(-2, 7):
        var checksum = 0
        var begin = perf_counter_ns()
        for i in range(iterations):
            var start = 1 + i % 2
            var values = _prefix[width](
                black_box(a[start : start + n]), black_box(b[start : start + n])
            )
            keep(values)
            checksum += values[(i * 97) % n] + values[n - 1]
        report(
            label,
            n,
            name,
            sample,
            iterations,
            perf_counter_ns() - begin,
            checksum,
        )


def _pairs(n: Int) -> Tuple[List[Float64], List[Float64]]:
    var state = UInt64(20261222)
    var a = List[Float64]()
    var b = List[Float64]()
    for _ in range(n + 2):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Float64(Int(state >> 56) - 128) / 8)
        b.append(Float64(Int((state >> 40) & 255) - 128) / 16)
    return (a^, b^)


@inline(.never)
def _product[
    width: Int
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises -> Float64:
    comptime if width == 0:
        var products = List[Float64](capacity=len(a))
        for i in range(len(a)):
            products.append(a[i] * b[i])
        keep(products)
        var acc = Float64(3)
        for value in products:
            acc += value
        return acc
    else:
        return dot_product[width](a, b, 3)


def _dot[
    width: Int
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], name: StringSpan) raises:
    var n = len(a) - 2
    for s in range(1, 3):
        var x = a[s : s + n]
        var y = b[s : s + n]
        assert_equal(_product[width](x, y), _product[0](x, y))
    var count = _iterations(n)
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(count):
            var s = 1 + i % 2
            var val = _product[width](
                black_box(a[s : s + n]), black_box(b[s : s + n])
            )
            keep(val)
            check += Int(128 * val)
        report(
            "dot-paired",
            n,
            name,
            sample,
            count,
            perf_counter_ns() - start,
            check,
        )


@inline(.never)
def _compact_all[
    width: Int
](
    a: ImmSpan[Int, _],
    b: ImmSpan[UInt8, _],
    dest: MutSpan[Int, _],
    capacity: Int,
) raises -> Int:
    var cursor = 0
    var count = 0
    while cursor < len(a):
        var (pos, written) = compact_masked[width](
            a, b, dest[count : min(len(dest), count + capacity)], cursor
        )
        cursor = pos
        count += written
    return count


def _compact[
    width: Int
](
    a: ImmSpan[Int, _],
    b: ImmSpan[UInt8, _],
    label: StringSpan,
    name: StringSpan,
    cap: Int,
) raises:
    var n = len(a) - 2
    var out_data = List[Int](length=n + 2, fill=0)
    for s in range(1, 3):
        var dest = out_data[1 : n + 1]
        var total = _compact_all[width](a[s : s + n], b[s : s + n], dest, cap)
        var at = 0
        for i in range(s, s + n):
            if b[i] != 0:
                assert_equal(dest[at], a[i])
                at += 1
        assert_equal(total, at)
    var turns = _iterations(n)
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            var s = 1 + i % 2
            var count = _compact_all[width](
                black_box(a[s : s + n]),
                black_box(b[s : s + n]),
                out_data[1 : n + 1],
                cap,
            )
            keep(out_data)
            check += count
            if count:
                check += out_data[1 + count // 2] + out_data[count]
        report(label, n, name, sample, turns, perf_counter_ns() - start, check)


def _byte_data(
    n: Int, mode: Int, variant: Int
) -> Tuple[List[UInt8], List[UInt8]]:
    var count = [1, 4, 32, 64, 8][mode]
    var state = UInt64(20261222 + 17 * variant)
    var needles = List[UInt8]()
    for i in range(count):
        needles.append(UInt8(count - 1 - i if variant else i))
    var data = List[UInt8]()
    for i in range(n + 1):
        state = state * 6364136223846793005 + 1442695040888963407
        var item = UInt8(64 + Int((state >> 32) % 192))
        if mode == 4:
            item = UInt8(state >> 56)
        if (mode == 1 and i == n) or (mode == 3 and i == 1):
            item = UInt8(count - 1)
        data.append(item)
    return (data^, needles^)


@inline(.never)
def _lookup[
    width: Int
](
    data: ImmSpan[UInt8, _], needles: ImmSpan[UInt8, _], query: ByteSet
) raises -> Int:
    comptime if width == 0:
        var fresh = ByteSet(needles)
        keep(fresh)
        return fresh.find_first(data).or_else(-1)
    else:
        return query.find_first[width](data).or_else(-1)


def _search[
    width: Int
](n: Int, mode: Int, label: StringSpan, name: StringSpan) raises:
    var inputs = List[List[UInt8]]()
    var sets = List[List[UInt8]]()
    var queries = List[ByteSet]()
    for variant in range(2):
        var (data, needles) = _byte_data(n, mode, variant)
        var query = ByteSet(needles)
        var answer = -1
        for i in range(n):
            if data[1 + i] in needles:
                answer = i
                break
        assert_equal(_lookup[width](data[1:], needles, query), answer)
        inputs.append(data^)
        sets.append(needles^)
        queries.append(query^)
    var count = 4096 if mode >= 3 else max(
        3, min(4096, 1048576 // (n * len(sets[0])))
    )
    for sample in range(-2, 7):
        var checksum = 0
        var begin = perf_counter_ns()
        for i in range(count):
            var k = i % 2
            keep(inputs[k])
            keep(sets[k])
            keep(queries[k])
            checksum += _lookup[width](inputs[k][1:], sets[k], queries[k])
        report(
            label, n, name, sample, count, perf_counter_ns() - begin, checksum
        )


def _build_byte_set(mode: Int):
    var sets = List[List[UInt8]]()
    for variant in range(2):
        var (_, needles) = _byte_data(1, mode, variant)
        sets.append(needles^)
    var n = len(sets[0])
    for sample in range(-2, 7):
        var check = 0
        var begin = perf_counter_ns()
        for i in range(4096):
            keep(sets[i % 2])
            var query = ByteSet(sets[i % 2])
            keep(query)
            check += len(query)
        report(
            "byteset-build",
            n,
            "construct",
            sample,
            4096,
            perf_counter_ns() - begin,
            check,
        )


def main() raises:
    header()
    for n in [1, 7, 32, 257, 4095, 65539, 1048579]:
        for mode in range(4):
            var (a, b) = _data(n, mode)
            var label = [
                "segment-none",
                "segment-all",
                "segment-periodic",
                "segment-random",
            ][mode]
            _segment[1](a, b, label, "scalar")
            _segment[2](a, b, label, "v2")
            _segment[4](a, b, label, "v4")
            _segment[8](a, b, label, "v8")
            _segment[16](a, b, label, "v16")
    for n in [1, 7, 32, 257, 4095, 65539, 1048579]:
        var (x, y) = _pairs(n)
        _dot[1](x, y, "scalar")
        _dot[0](x, y, "materialized")
        _dot[2](x, y, "v2")
        _dot[4](x, y, "v4")
        _dot[8](x, y, "v8")
        _dot[16](x, y, "v16")
    for n in [1, 7, 32, 257, 4095, 65539, 1048579]:
        for mode in range(5):
            var (a, b) = _data(n, mode)
            if mode == 4:
                for i in range(n + 2):
                    b[i] = UInt8(255 if a[i] >= 0 else 0)
            var label = [
                "compact-none",
                "compact-all",
                "compact-periodic",
                "compact-random",
                "compact-half",
            ][mode]
            _compact[1](a, b, label, "scalar", n)
            _compact[8](a, b, label, "v8", n)
            _compact[16](a, b, label, "v16", n)
            _compact[32](a, b, label, "v32", n)
            _compact[64](a, b, label, "v64", n)
            _compact[1](a, b, label, "paged", 31)
            _compact[32](a, b, label, "paged32", 31)
    for mode in range(5):
        _build_byte_set(mode)
    for n in [1, 7, 32, 257, 4095, 65539]:
        for mode in range(5):
            var label = [
                "membership-absent1",
                "membership-last4",
                "membership-absent32",
                "membership-first64",
                "membership-random8",
            ][mode]
            _search[1](n, mode, label, "scalar")
            _search[0](n, mode, label, "rebuild")
            _search[8](n, mode, label, "v8")
            _search[16](n, mode, label, "v16")
            _search[32](n, mode, label, "v32")
            _search[64](n, mode, label, "v64")
