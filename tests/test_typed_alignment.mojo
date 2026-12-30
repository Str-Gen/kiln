"""Check actual addresses with odd, even and wide element strides."""
from std.testing import TestSuite, assert_equal
from std.memory import Alignment
from std.sys import size_of
from std.collections import Array, Span, ImmSpan
from datastructures import AlignedBuffer, alignment_window, typed_alignment


@fieldwise_init
struct RGB(Copyable, Movable):
    var a: UInt8
    var b: UInt8
    var c: UInt8


@fieldwise_init
struct Two(Copyable, Movable):
    var a: UInt8
    var b: UInt8


@fieldwise_init
struct Odd(Movable):
    var pad: UInt8
    var items: Array[Two, 64]


def _check[T: Copyable & Deinitable, //, a: Int](data: ImmSpan[T, _]) raises:
    var alignment = max(a, Alignment.of[T]().bytes())
    assert_equal(typed_alignment[T, a](), alignment)
    assert_equal(typed_alignment[T](), Alignment.of[T]().bytes())
    var stride = size_of[T]()
    for offset in range(32):
        var items = data[offset:]
        var address = Int(items.unsafe_ptr())
        var prefix = len(items)
        for i in range(len(items)):
            if (address + i * stride) % alignment == 0:
                prefix = i
                break
        for n in range(len(items) + 1):
            var w = alignment_window[a](items[:n])
            var first = min(prefix, n)
            var last = n
            while last > first and (address + last * stride) % alignment:
                last -= 1
            assert_equal(w.prefix, first)
            assert_equal(w.body, last - first)
            assert_equal(w.suffix, n - last)


def _all[T: Copyable & Deinitable](item: T) raises:
    var row = AlignedBuffer[T, 256](101, init_with=lambda i: item.copy())
    comptime for a in [1, 2, 8, 16, 32, 64, 256]:
        _check[a](row.span())
        var w = alignment_window[a](row.span())
        assert_equal(w.prefix, 0)


def test_scalar_and_record_strides() raises:
    _all(UInt8(1))
    _all(UInt64(2))
    _all(RGB(0, 0, 0))
    _all(Two(0, 0))
    _all(Array[UInt16, 3](fill=2))
    _all(Array[UInt8, 15](fill=3))
    _all(SIMD[DType.float32, 4](1))


def test_unreachable_and_huge_period() raises:
    var bytes = AlignedBuffer[UInt8, 64](129, init_with=lambda i: UInt8(i))

    # Alignment of Two is one. An odd address stays odd with stride two.
    def make(i: Int) -> Odd:
        return Odd(0, Array[Two, 64](fill=Two(0, 0)))

    var holder = AlignedBuffer[Odd, 64](1, init_with=make)
    var odd = Span(holder.span()[0].items)
    assert_equal(Int(odd.unsafe_ptr()) % 2, 1)
    var split = alignment_window[64](odd)
    assert_equal(split.prefix, 64)
    assert_equal(split.body, 0)
    assert_equal(split.suffix, 0)
    var big = alignment_window[1 << 60](bytes.span())
    assert_equal(big.prefix + big.suffix, 129)
    assert_equal(big.body, 0)
    var triples = AlignedBuffer[RGB, 64](87, init_with=lambda i: RGB(0, 0, 0))
    var wide = alignment_window[1 << 60](triples.span())
    assert_equal(wide.prefix + wide.suffix, 87)
    assert_equal(wide.body, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
