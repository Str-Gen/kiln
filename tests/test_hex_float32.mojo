from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import hex_float_string, HexFloatError
from hex_float_model import check


def test_canonical_binary32() raises:
    assert_equal(hex_float_string(Float32(0)), "0p+0")
    assert_equal(
        hex_float_string(bitcast[.float32](UInt32(0x80000000))), "-0p+0"
    )
    assert_equal(hex_float_string(Float32(1)), "1p+0")
    assert_equal(hex_float_string(Float32(-0.25)), "-1p-2")
    assert_equal(hex_float_string(Float32(10.5)), "1.5p+3")
    assert_equal(
        hex_float_string(bitcast[.float32](UInt32(1))), "0.000002p-126"
    )
    assert_equal(
        hex_float_string(bitcast[.float32](UInt32(0x007FFFFF))), "0.fffffep-126"
    )
    assert_equal(
        hex_float_string(bitcast[.float32](UInt32(0x00800000))), "1p-126"
    )
    assert_equal(
        hex_float_string(bitcast[.float32](UInt32(0xFF7FFFFF))),
        "-1.fffffep+127",
    )
    assert_equal(hex_float_string[8, True](Float32(15.75)), "1.F8P+3")


def test_binary32_exponents_and_nibbles() raises:
    for exponent in range(255):
        for fraction in [UInt32(0), 1, 0x7FFFFF, 0x040000, 0x05A0F0, 0x70123F]:
            var bits = (UInt32(exponent) << 23) | fraction
            check(bitcast[.float32](bits))
            check(bitcast[.float32](bits | 0x80000000))
    for k in range(23):
        check(bitcast[.float32](UInt32(1) << UInt32(k)))


def test_binary32_random_bits() raises:
    var state = UInt64(20261230)
    for _ in range(8192):
        state = state * 6364136223846793005 + 1442695040888963407
        var bits = UInt32(state >> 32)
        if bits & 0x7F800000 != 0x7F800000:
            check(bitcast[.float32](bits))


def test_binary32_nonfinite() raises:
    for bits in [UInt32(0x7F800000), 0xFF800000, 0x7F800001, 0xFFC00003]:
        with assert_raises(error=HexFloatError.nonfinite()):
            _ = hex_float_string(bitcast[.float32](bits))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
