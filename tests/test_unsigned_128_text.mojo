"""Exercise both halves of a 128-bit unsigned word at every radix."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import integer_string, IntegerTextError
from wide_text_model import check_text, draw


def test_extremes_and_random_words() raises:
    assert_equal(
        integer_string(UInt128.max), "340282366920938463463374607431768211455"
    )
    assert_equal(
        integer_string[32, True](UInt128.max, 16),
        "FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF",
    )
    var state = UInt64(20261230)
    for base in range(2, 37):
        var mid = UInt128(1) << 127
        var half = UInt128(1) << 64
        for x in [
            UInt128(0),
            UInt128(1),
            half - 1,
            half,
            half + 1,
            mid - 1,
            mid,
            mid + 1,
            UInt128.max - 1,
            UInt128.max,
        ]:
            check_text(x, base)
        for _ in range(31):
            check_text(draw(state), base)


def test_radix_transitions_and_signed_overlap() raises:
    for base in range(2, 37):
        var p = UInt128(1)
        while True:
            for x in [p - 1, p, p + 1]:
                check_text(x, base)
                if x <= UInt128(Int128.max):
                    assert_equal(
                        integer_string[16](x, base),
                        integer_string[8](Int128(x), base),
                    )
            if p > UInt128.max // UInt128(base):
                break
            p *= UInt128(base)


def test_owned_results_and_errors() raises:
    var first = integer_string(UInt128.max, 2)
    var copy = first.copy()
    first += String("!")
    assert_equal(copy.byte_length(), 128)
    assert_equal(first.byte_length(), 129)
    for b in [Int.min, -2, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = integer_string(UInt128.max, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
