"""Check 128-bit signed spelling in every supported alphabet."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import IntegerTextError, integer_string
from wide_text_model import check_text, draw


def test_extremes_and_random_words() raises:
    assert_equal(
        integer_string(Int128.min), "-170141183460469231731687303715884105728"
    )
    assert_equal(
        integer_string(Int128.max), "170141183460469231731687303715884105727"
    )
    assert_equal(integer_string[8, True](Int128(-255), 16), "-FF")
    var state = UInt64(20261230)
    for base in range(2, 37):
        for x in [
            Int128.min,
            Int128.min + 1,
            Int128.max,
            Int128(-1),
            Int128(0),
            Int128(1),
            Int128(Int64.min),
            Int128(UInt64.max),
            Int128(UInt64.max) + 1,
        ]:
            check_text(x, base)
        for _ in range(31):
            check_text(bitcast[.int128](draw(state)), base)


def test_powers_and_padded_groups() raises:
    for base in range(2, 37):
        var p = Int128(1)
        while True:
            for x in [p - 1, p, p + 1]:
                check_text(x, base)
                check_text(-x, base)
            if p > Int128.max // Int128(base):
                break
            p *= Int128(base)


def test_invalid_radix() raises:
    for base in [Int.min, -1, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = integer_string(Int128.min, base)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
