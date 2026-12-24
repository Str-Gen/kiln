"""Backward searches on borrowed offsets and independent lanes."""
from std.math import nan
from std.testing import TestSuite, assert_equal
from datastructures import (
    find_last,
    find_last_not,
    find_last_if,
    find_last_if_not,
    LanePredicate,
)
from sequence_cases import EqualsByte, flags


def test_every_short_pattern() raises:
    for n in range(11):
        for bits in range(1 << n):
            var data = flags(n, bits)
            var a = data[1 : n + 1]
            var last = n
            var other = n
            for i in range(n):
                if a[i] == 1:
                    last = i
                else:
                    other = i
            assert_equal(find_last(a, UInt8(1)), last)
            assert_equal(find_last_not(a, UInt8(1)), other)
            assert_equal(find_last_if(a, lambda x: x != 0), last)
            assert_equal(find_last_if_not(a, lambda x: x != 0), other)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                assert_equal(find_last[w](a, UInt8(1)), last)
                assert_equal(find_last_not[w](a, UInt8(1)), other)
                assert_equal(find_last_if[w](a, EqualsByte(1)), last)
                assert_equal(find_last_if_not[w](a, EqualsByte(1)), other)


def test_seams_and_absence() raises:
    var a = List[UInt8](length=205, fill=0)
    a[0] = 1
    a[204] = 1
    for end in range(2, 205):
        var pos = 1 + (end * 131 + 19) % (end - 1)
        a[pos] = 1
        var mid = 1 + (pos - 1) // 2
        a[mid] = 1
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            assert_equal(find_last[w](a[1:end], UInt8(1)), pos - 1)
            assert_equal(find_last_not[w](a[1:end], UInt8(0)), pos - 1)
            assert_equal(find_last[w](a[1:end], UInt8(2)), end - 1)
        a[pos] = 0
        a[mid] = 0


@fieldwise_init
struct _Entry(Movable):
    var rank: Int


def test_callback_visits_and_borrowed_keys() raises:
    var names: List[String] = ["z", "a", "z", "z"]
    assert_equal(find_last(names, String("z")), 3)
    assert_equal(find_last_not(names, String("z")), 1)
    var a = List[_Entry]()
    for i in range(10):
        a.append(_Entry(i))
    var calls = List[Int]()

    def before(x: _Entry) {mut calls} -> Bool:
        calls.append(x.rank)
        return x.rank < 7

    assert_equal(find_last_if(a, before), 6)
    var expected: List[Int] = [9, 8, 7, 6]
    assert_equal(calls, expected)
    assert_equal(find_last_if_not(a, before), 9)
    assert_equal(len(calls), 5)
    assert_equal(a[9].rank, 9)


@fieldwise_init
struct _Missing(LanePredicate):
    comptime dtype = DType.float64

    def matches[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.bool, w]:
        return x.ne(x)


def test_nan_and_signed_zero() raises:
    var q = nan[.float64]()
    var a: List[Float64] = [0, -0.0, q, 1, -0.0, q, 2, 3, 4]
    assert_equal(find_last(a, q), len(a))
    comptime for w in [1, 2, 4, 8]:
        assert_equal(find_last[w](a, q), len(a))
        assert_equal(find_last_not[w](a, q), 8)
        assert_equal(find_last[w](a, Float64(0)), 4)
        assert_equal(find_last_if[w](a, _Missing()), 5)
        assert_equal(find_last_if_not[w](a[:6], _Missing()), 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
