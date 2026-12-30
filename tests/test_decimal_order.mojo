"""Explicit total order of decimal representations and partial numeric order."""

from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import Decimal64, ExtendedDecimal64 as D


def test_order_table() raises:
    var labels = [
        "-NaN999999999999999",
        "-NaN1",
        "-NaN",
        "-sNaN8",
        "-sNaN",
        "-Inf",
        "-9999999999999999e369",
        "-2",
        "-1",
        "-1.0",
        "-1.00",
        "-0.1",
        "-1e-398",
        "-0e369",
        "-0",
        "-0.000",
        "-0e-398",
        "0e-398",
        "0.000",
        "0",
        "0e369",
        "1e-398",
        "0.1",
        "1.00",
        "1.0",
        "1",
        "2",
        "9999999999999999e369",
        "Inf",
        "sNaN",
        "sNaN8",
        "NaN",
        "NaN1",
        "NaN999999999999999",
    ]
    var ranks = [
        0,
        0,
        0,
        0,
        0,
        1,
        2,
        3,
        4,
        4,
        4,
        5,
        6,
        7,
        7,
        7,
        7,
        7,
        7,
        7,
        7,
        8,
        9,
        10,
        10,
        10,
        11,
        12,
        13,
        0,
        0,
        0,
        0,
        0,
    ]
    assert_equal(len(labels), len(ranks))
    for i in range(len(labels)):
        var a = D.parse(labels[i])
        for j in range(len(labels)):
            var b = D.parse(labels[j])
            var t = Int(i > j) - Int(i < j)
            assert_equal(a.total_compare(b), t)
            assert_equal((-b).total_compare(-a), t)
            assert_equal(a.same_representation(b), i == j)
            var cmp = a.numeric_compare(b)
            if ranks[i] == 0 or ranks[j] == 0:
                assert_false(Bool(cmp))
            else:
                assert_equal(
                    cmp.value(),
                    Int(ranks[i] > ranks[j]) - Int(ranks[i] < ranks[j]),
                )


def test_zero_cohorts() raises:
    for q in range(-398, 369):
        var a = D.zero(q)
        var b = D.zero(q + 1)
        assert_equal(a.numeric_compare(-b).value(), 0)
        assert_equal(a.total_compare(b), -1)
        assert_equal((-a).total_compare(-b), 1)
        assert_equal((-a).total_compare(a), -1)


def test_cohorts_and_neighbors() raises:
    for q in range(-398, 355):
        var fine = D(Decimal64(1000000000000000, q))
        var coarse = D(Decimal64(1, q + 15))
        var below = D(Decimal64(999999999999999, q))
        var above = D(Decimal64(1000000000000001, q))
        assert_equal(fine.numeric_compare(coarse).value(), 0)
        assert_equal(fine.total_compare(coarse), -1)
        assert_equal((-fine).total_compare(-coarse), 1)
        for x in [fine, coarse]:
            assert_equal(x.numeric_compare(above).value(), -1)
            assert_equal(x.numeric_compare(below).value(), 1)
            assert_equal(x.total_compare(above), -1)
            assert_equal(x.total_compare(below), 1)


def test_all_powers_of_ten() raises:
    # Each quantum admits exactly 16 powers of ten as coefficients.
    var count = 0
    var prev = D.zero()
    var last = -399
    for e in range(-398, 385):
        var p = 1000000000000000
        for d in range(15, -1, -1):
            if -398 <= e - d <= 369:
                var x = D(Decimal64(p, e - d))
                var expected = -Int(last < e)
                assert_equal(prev.total_compare(x), -1)
                assert_equal(prev.numeric_compare(x).value(), expected)
                assert_equal((-x).total_compare(-prev), -1)
                assert_equal((-x).numeric_compare(-prev).value(), expected)
                last = e
                prev = x
                count += 1
            p //= 10
    assert_equal(count, 16 * 768)


def test_exact_aligned_integers() raises:
    var state = UInt64(20261230)
    for _ in range(4096):
        var values = List[D]()
        var integers = List[Int128]()
        for _ in range(2):
            state = state * 6364136223846793005 + 1442695040888963407
            var c = Int(state % 19999999999999999) - 9999999999999999
            var q = Int(state >> 32) % 23
            var n = Int128(c)
            for _ in range(q):
                n *= 10
            values.append(D(Decimal64(c, q)))
            integers.append(n)
        var expected = Int(integers[0] > integers[1]) - Int(
            integers[0] < integers[1]
        )
        var a = values[0]
        var b = values[1]
        assert_equal(a.numeric_compare(b).value(), expected)
        if expected:
            assert_equal(a.total_compare(b), expected)
            assert_equal(b.total_compare(a), -expected)
        assert_true(a.same_representation(a))
        assert_equal(a.total_compare(a), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
