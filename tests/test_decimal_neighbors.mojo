from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import Decimal64, Decimal64Error
from decimal64_model import terms


def test_zero_and_limits() raises:
    for e in [-398, -39, 0, 369]:
        terms(Decimal64(0, e).next_up(), 1, -398)
        terms(Decimal64(0, e).next_down(), -1, -398)
    terms(Decimal64(-1, -398).next_up(), 0, -398)
    terms(Decimal64(1, -398).next_down(), 0, -398)
    terms(Decimal64(1).next_up(), 1000000000000001, -15)
    terms(Decimal64(1).next_down(), 9999999999999999, -16)
    var last = Decimal64(9999999999999999, 369)
    with assert_raises(error=Decimal64Error.overflow):
        _ = last.next_up()
    with assert_raises(error=Decimal64Error.overflow):
        _ = (-last).next_down()


def test_decades_and_inverse_steps() raises:
    for e in range(-398, 385):
        var x = Decimal64(1, e)
        var prev = x.next_down()
        var following = x.next_up()
        assert_true(prev < x and x < following)
        assert_equal(following - x, Decimal64(1, max(-398, e - 15)))
        assert_equal(x - prev, Decimal64(1, max(-398, e - 16)))
        assert_equal(prev.next_up(), x)
        assert_equal(following.next_down(), x)
        assert_equal((-x).next_down(), -following)
        assert_equal((-x).next_up(), -prev)


def test_subnormal_neighbors_use_smallest_step() raises:
    for c in [-8, -1, 1, 7]:
        for e in range(-398, -383):
            var x = Decimal64(c, e)
            var tiny = Decimal64(1, -398)
            assert_equal(x.next_up(), x + tiny)
            assert_equal(x.next_down(), x - tiny)
            assert_equal(x.next_up().next_down(), x)
            assert_equal(x.next_down().next_up(), x)
    terms(Decimal64(7, -384).next_up(), 700000000000001, -398)
    terms(Decimal64(7, -384).next_down(), 699999999999999, -398)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
