"""Single unaligned fields and in-place conversions. See docs/algorithm-benchmarks.md."""
from std.benchmark import black_box, keep
from std.collections import MutSpan
from std.sys import simd_width_of
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import load_integer, store_integer, swap_byte_order
from timing import header, report


def _data(n: Int) -> List[UInt8]:
    var a = List[UInt8](capacity=n)
    var s = UInt64(20261221)
    for _ in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        a.append(UInt8(s >> 56))
    return a^


def _field[bits: Int, write: Bool, standard: Bool](label: StringSpan) raises:
    comptime it = 262144
    var a = _data(68)
    comptime size = bits // 8
    for pos in range(64):
        comptime if write:
            var probe = a.copy()
            var expected = a.copy()
            var x = UInt32(0x8123 + pos * 7919)
            store_integer[.uint32, .big, bits=bits](probe, x, pos)
            var bytes = x.as_bytes[endian=.big]()
            for j in range(size):
                expected[pos + j] = bytes[4 - size + j]
            assert_equal(probe, expected)
        else:
            var expected = UInt32(0)
            for j in range(size):
                expected = (expected << 8) | UInt32(a[pos + j])
            assert_equal(
                load_integer[.uint32, .big, bits=bits](a, pos), expected
            )
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(it):
            var pos = black_box(i & 63)
            comptime if write:
                var x = UInt32(i * 61)
                comptime if standard:
                    var bytes = x.as_bytes[endian=.big]()
                    comptime for j in range(4):
                        a[pos + j] = bytes[j]
                else:
                    store_integer[.uint32, .big, bits=bits](a, x, pos)
                keep(a)
                checksum += Int(a[pos + bits // 8 - 1])
            else:
                var x: UInt32
                comptime if standard:
                    var bytes = Array[UInt8, 4](fill=0)
                    comptime for j in range(4):
                        bytes[j] = a[pos + j]
                    x = UInt32.from_bytes[endian=.big](bytes)
                else:
                    x = load_integer[.uint32, .big, bits=bits](a, pos)
                checksum += Int(x)
        report(
            label,
            1,
            "stdlib" if standard else "scalar",
            sample,
            it,
            perf_counter_ns() - start,
            checksum,
        )


@inline(.never)
def _swap[bits: Int, w: Int](a: MutSpan[UInt8, _]) raises:
    swap_byte_order[bits, w](a)


def _bulk[
    bits: Int, w: Int
](n: Int, label: StringSpan, name: StringSpan) raises:
    comptime size = bits // 8
    var it = max(2, min(4096, 1048576 // n))
    it += it % 2
    var a = _data(size * n + 1)
    var original = a.copy()
    var view = Span(a)[1:]
    _swap[bits, w](view)
    for i in range(len(view)):
        assert_equal(
            view[i], original[1 + i // size * size + size - 1 - i % size]
        )
    _swap[bits, w](view)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(it):
            _swap[bits, w](view)
            keep(view)
            checksum += Int(view[i % len(view)])
        report(label, n, name, sample, it, perf_counter_ns() - start, checksum)
    assert_equal(a, original)


def main() raises:
    header()
    _field[24, False, False]("load24")
    _field[24, True, False]("store24")
    comptime for stdlib in [False, True]:
        _field[32, False, stdlib]("load32")
        _field[32, True, stdlib]("store32")
    for n in [3, 17, 4099, 1048579]:
        comptime for bits in [16, 24, 32, 64]:
            var label = String("swap", bits)
            _bulk[bits, 1](n, label, "scalar")
            comptime if bits != 24:
                _bulk[bits, 4](n, label, "w4")
                _bulk[bits, simd_width_of[UInt8]() // (bits // 8)](
                    n, label, "native"
                )
