from std.testing import TestSuite, assert_equal
from datastructures import StaticRatio, BigRational


def check[a: Int, b: Int, c: Int, d: Int]() raises:
    var left = StaticRatio[a, b]()
    var right = StaticRatio[c, d]()
    var x = BigRational(a, b)
    var y = BigRational(c, d)
    assert_equal(left == right, x == y)
    assert_equal(left != right, x != y)
    assert_equal(left < right, x < y)
    assert_equal(left <= right, x <= y)
    assert_equal(left > right, x > y)
    assert_equal(left >= right, x >= y)


def test_neighbors_and_extremes() raises:
    check[Int.max - 1, Int.max, Int.max - 2, Int.max - 1]()
    check[Int.min, 17, Int.min + 1, 17]()
    check[Int.min, 1, Int.max, 1]()
    check[-1, Int.max, 0, Int.min]()
    check[Int.min, Int.min, 42, 42]()


def test_signed_order() raises:
    comptime for j in range(-5, 6):
        check[1, -3, j, 9]()
        check[2, 6, j, -9]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
