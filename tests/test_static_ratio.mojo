from std.testing import TestSuite, assert_equal
from datastructures import StaticRatio


def test_reduced_terms_and_sign() raises:
    comptime R = StaticRatio[966, -483]
    comptime assert R.numerator == -2
    comptime assert R.denominator == 1
    assert_equal(String(R()), "-2")
    assert_equal(String(StaticRatio[-42, -56]()), "3/4")
    assert_equal(String(StaticRatio[15, -50]()), "-3/10")
    assert_equal(String(StaticRatio[0, Int.min]()), "0")
    assert_equal(String(StaticRatio[4]()), "4")


def test_same_reduced_type() raises:
    var half: StaticRatio[1, 2] = StaticRatio[-19, -38]()
    var three: StaticRatio[3] = half * StaticRatio[24, 4]()
    assert_equal(String(three), "3")


def test_minimum_with_both_signs() raises:
    comptime A = StaticRatio[Int.min, Int.min]
    comptime B = StaticRatio[2, Int.min]
    comptime C = StaticRatio[Int.min]
    comptime assert A.numerator == A.denominator == 1
    comptime assert B.numerator == -1 and B.denominator == 1 << 62
    comptime assert C.numerator == Int.min
    assert_equal(String(C()), String(Int.min))
    assert_equal(String(B()), "-1/4611686018427387904")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
