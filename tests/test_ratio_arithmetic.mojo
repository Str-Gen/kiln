from std.testing import TestSuite, assert_equal
from datastructures import StaticRatio, BigRational


def check[a: Int, b: Int, c: Int, d: Int]() raises:
    var left = StaticRatio[a, b]()
    var right = StaticRatio[c, d]()
    var x = BigRational(a, b)
    var y = BigRational(c, d)
    assert_equal(String(left + right), String(x + y))
    assert_equal(String(left - right), String(x - y))
    assert_equal(String(left * right), String(x * y))
    comptime if c != 0:
        assert_equal(String(left / right), String(x / y))


def test_small_matrix() raises:
    comptime for j in range(-4, 5):
        check[5, 6, j, -15]()
        check[0, -9, j, 4]()


def test_reduce_before_range_check() raises:
    assert_equal(
        String(StaticRatio[Int.max - 1, Int.max]() + StaticRatio[1, Int.max]()),
        "1",
    )
    var a = StaticRatio[Int.max, Int.max - 1]()
    var b = StaticRatio[Int.max - 1, Int.max]()
    assert_equal(String(a * b), "1")
    assert_equal(String(a / a), "1")
    assert_equal(String(StaticRatio[Int.min]() - StaticRatio[Int.min]()), "0")
    assert_equal(String(StaticRatio[Int.min]() / StaticRatio[Int.min]()), "1")
    assert_equal(
        String(StaticRatio[Int.min]() * StaticRatio[1, 2]()),
        "-4611686018427387904",
    )


def test_nested_operations() raises:
    var x = StaticRatio[-4, 5]()
    var y = StaticRatio[9, 7]()
    var result = (x + y) * (x - y) / (y * y - x * x)
    assert_equal(String(result), "-1")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
