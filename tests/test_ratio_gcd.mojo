from std.math import gcd, lcm
from std.testing import TestSuite, assert_equal
from datastructures import StaticRatio


def test_ticks_are_coprime_multiples() raises:
    var a = StaticRatio[1001, 30000]()
    var b = StaticRatio[1, 48000]()
    var tick = a.gcd(b)
    assert_equal(String(tick), "1/240000")
    assert_equal(String(a / tick), "8008")
    assert_equal(String(b / tick), "5")
    assert_equal(String(b.gcd(a)), "1/240000")


def test_zero_and_signed_ticks() raises:
    var zero = StaticRatio[0]()
    var a = StaticRatio[-8, 12]()
    assert_equal(String(a.gcd(zero)), "2/3")
    assert_equal(String(zero.gcd(a)), "2/3")
    assert_equal(String(a.gcd(StaticRatio[4, 5]())), "2/15")
    assert_equal(String(zero.gcd(zero)), "0")
    assert_equal(String(StaticRatio[Int.min]().gcd(StaticRatio[4]())), "4")


def check[a: Int, b: Int, c: Int, d: Int]() raises:
    comptime X = StaticRatio[a, b]
    comptime Y = StaticRatio[c, d]
    comptime G = type_of(X().gcd(Y()))
    comptime P = type_of(X() / G())
    comptime Q = type_of(Y() / G())
    comptime assert P.denominator == 1 and Q.denominator == 1
    assert_equal(gcd(P.numerator, Q.numerator), 1)
    assert_equal(G.numerator, gcd(X.numerator, Y.numerator))
    assert_equal(G.denominator, lcm(X.denominator, Y.denominator))


def test_integer_grid_matches_standard_library() raises:
    comptime for j in range(1, 17):
        check[j + 1, j, 5, 45]()
        check[59, j, 13, 390]()
    check[1001, 30000, 1, 48000]()
    check[Int.max, Int.max - 1, 2, Int.max - 1]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
