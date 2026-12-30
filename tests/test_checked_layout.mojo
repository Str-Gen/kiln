"""Compare typed layouts to the stdlib and integer byte-by-byte alignment."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import Alignment, Layout
from std.sys import size_of
from std.collections import Array
from datastructures import AlignedLayout, AlignmentError, checked_layout


def _compare[T: AnyType, a: Int]() raises:
    comptime minimum = max(Alignment.of[T]().bytes(), a)
    comptime spec = Alignment.of_bytes[minimum]()
    var limit = (Int.max - (minimum - 1)) // size_of[T]()
    for n in [0, 1, 7, 256, limit - 1, limit]:
        var native = Layout[T, alignment=spec](length=n)
        var got = checked_layout[T, a](n)
        assert_equal(len(got), len(native))
        assert_equal(len(got.as_byte_layout()), len(native.as_byte_layout()))
        assert_equal(type_of(got).alignment.bytes(), minimum)
    with assert_raises(error=AlignmentError.negative):
        _ = checked_layout[T, a](Int.min)
    if limit < Int.max:
        with assert_raises(error=AlignmentError.overflow):
            _ = checked_layout[T, a](limit + 1)


def test_stdlib() raises:
    comptime for a in [1, 2, 16, 64, 4096]:
        _compare[UInt8, a]()
        _compare[Int, a]()
        _compare[Array[UInt16, 3], a]()
        _compare[SIMD[DType.float32, 4], a]()


def test_plan() raises:
    var plan = AlignedLayout()
    assert_equal(plan.alignment(), 1)
    assert_equal(plan.stride(), 0)
    assert_equal(plan.byte_size(Int.max), 0)
    var end = 0
    var alignment = 1
    var x = UInt64(20261230)
    for step in range(4096):
        x = x * 6364136223846793005 + 1442695040888963407
        var n = Int(x >> 33) % 16
        var index = Int(x >> 21) % 4
        var align = [1, 8, 32, 2][index]
        var size = [1, 8, 4, 6][index]
        while end % align:
            end += 1
        var start: Int
        if index == 0:
            start = plan.append[UInt8](n)
        elif index == 1:
            start = plan.append[UInt64](n)
        elif index == 2:
            start = plan.append[Float32, 32](n)
        else:
            start = plan.append[Array[UInt16, 3]](n)
        assert_equal(start, end)
        end += size * n
        alignment = max(alignment, align)
        var stride = end
        while stride % alignment:
            stride += 1
        assert_equal(plan.alignment(), alignment)
        assert_equal(len(plan), end)
        assert_equal(plan.stride(), stride)
        assert_equal(plan.byte_size(step), stride * step)


def test_rounding_and_rollback() raises:
    var layout = AlignedLayout()
    assert_equal(layout.append[UInt8](), 0)
    assert_equal(layout.append[UInt32, 64](0), 64)
    assert_equal(len(layout), 64)
    var copy = layout
    assert_equal(copy.append[UInt8](), 64)
    assert_equal(copy.stride(), 128)
    assert_equal(layout.stride(), 64)
    with assert_raises(error=AlignmentError.negative):
        _ = layout.byte_size(-1)
    with assert_raises(error=AlignmentError.overflow):
        _ = layout.byte_size(Int.max // 64 + 1)
    assert_equal(layout.byte_size(Int.max // 64), Int.max - 63)
    with assert_raises(error=AlignmentError.negative):
        _ = layout.append[UInt8](-1)
    with assert_raises(error=AlignmentError.overflow):
        _ = layout.append[UInt8](Int.max)
    assert_equal(layout.append[UInt8](Int.max - 127), 64)
    with assert_raises(error=AlignmentError.overflow):
        _ = layout.append[UInt8]()
    with assert_raises(error=AlignmentError.overflow):
        _ = layout.append[UInt8, 128](0)
    assert_equal(len(layout), Int.max - 63)
    assert_equal(layout.alignment(), 64)
    assert_equal(layout.stride(), Int.max - 63)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
