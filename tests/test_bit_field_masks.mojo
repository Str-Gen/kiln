from std.sys import bit_width_of
from std.testing import TestSuite, assert_equal
from datastructures import bit_field_mask


def _check[dtype: DType, offset: Int, width: Int]() raises:
    comptime value = bit_field_mask[dtype, offset, width]()
    var expected = UInt64(0)
    for i in range(offset, offset + width):
        expected |= UInt64(1) << UInt64(i)
    assert_equal(UInt64(value), expected)


def _all_small[dtype: DType]() raises:
    comptime bits = bit_width_of[dtype]()
    comptime for offset in range(bits + 1):
        comptime for width in range(bits - offset + 1):
            _check[dtype, offset, width]()


def _wide[dtype: DType]() raises:
    comptime bits = bit_width_of[dtype]()
    comptime for offset in [0, 1, 7, 8, bits // 2, bits - 1, bits]:
        _check[dtype, offset, 0]()
        _check[dtype, offset, bits - offset]()
        _check[dtype, offset, (bits - offset) // 2]()
        comptime if offset < bits:
            _check[dtype, offset, 1]()


def test_masks() raises:
    _all_small[.uint8]()
    _all_small[.uint16]()
    _wide[.uint32]()
    _wide[.uint64]()
    _wide[.uint]()
    assert_equal(bit_field_mask[.uint64, 0, 64](), UInt64.max)
    assert_equal(bit_field_mask[.uint8, 2, 4](), UInt8(0x3C))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
