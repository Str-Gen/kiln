"""Inclusive clipping, first change, borrowed records and ordered masks."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.math import clamp, nan, inf, isnan
from std.memory import bitcast
from datastructures import (
    ClampError,
    clamp_range,
    clamped_range,
    first_unclamped,
    is_clamped,
)


def test_empty_singleton_and_reversed() raises:
    var a = List[Int]()
    assert_equal(first_unclamped(a, 4, 4), 0)
    assert_equal(clamped_range(a, 4, 4), a)
    with assert_raises(error=ClampError.invalid_bounds):
        clamp_range(a, 5, 4)
    a = [5, -3, 12, 4]
    assert_equal(first_unclamped(a, 4, 4), 0)
    assert_false(is_clamped(5, 4, 4))
    assert_true(is_clamped(4, 4, 4))
    clamp_range(a, 4, 4)
    var expected: List[Int] = [4, 4, 4, 4]
    assert_equal(a, expected)
    assert_equal(first_unclamped(a, 4, 4), len(a))
    with assert_raises(error=ClampError.invalid_bounds):
        clamp_range(a, 2, 1)
    assert_equal(a, expected)


def test_custom_order_and_early_exit() raises:
    var data: List[String] = ["z", "m", "l", "a", "b"]
    var calls = 0

    def descending(x: String, y: String) {mut calls} -> Bool:
        calls += 1
        return x > y

    assert_equal(first_unclamped(data, String("z"), String("c"), descending), 3)
    assert_equal(calls, 9)
    assert_true(is_clamped(String("q"), String("z"), String("c"), descending))
    var result = clamped_range(data, String("m"), String("c"), descending)
    var expected: List[String] = ["m", "m", "l", "c", "c"]
    assert_equal(result, expected)
    assert_equal(data[0], String("z"))
    clamp_range(data, String("m"), String("c"), descending)
    assert_equal(data, expected)
    with assert_raises(error=ClampError.invalid_bounds):
        _ = first_unclamped(data, String("c"), String("z"), descending)


@fieldwise_init
struct _Entry(Copyable, Movable):
    var rank: Int
    var tag: String


def test_ties_keep_original_record() raises:
    var data: List[_Entry] = [
        {1, "low"},
        {2, "first"},
        {3, "second"},
        {4, "high"},
    ]
    var low = _Entry(2, "A")
    var high = _Entry(3, "B")

    def less(x: _Entry, y: _Entry) -> Bool:
        return x.rank < y.rank

    clamp_range(data, low, high, less)
    assert_equal(data[0].tag, String("A"))
    assert_equal(data[1].tag, String("first"))
    assert_equal(data[2].tag, String("second"))
    assert_equal(data[3].tag, String("B"))


def test_first_change_all_positions() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var a = List[UInt8](length=135, fill=12)
        for i in range(132):
            a[i + 1] = UInt8(0 if i % 2 else 77)
            assert_equal(first_unclamped[w](a[1:], UInt8(10), UInt8(14)), i)
            a[i + 1] = 12
        assert_equal(first_unclamped[w](a, UInt8(10), UInt8(14)), len(a))


def test_model_and_stdlib() raises:
    var src = List[Int32]()
    for k in range(259):
        src.append(Int32((197 * k + 55) % 251 - 125))
    var lo = Int32(-39)
    var hi = Int32(25)
    var original = src.copy()
    var model = List[Int32]()
    for v in src:
        var t = lo if v < lo else hi if v > hi else v
        assert_equal(t, clamp(v, lo, hi))
        model.append(t)
    assert_equal(clamped_range(src, lo, hi), model)
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(68):
            var copy = clamped_range[w](src[1 : 1 + n], lo, hi)
            var mutating = src.copy()
            clamp_range[w](mutating[1 : 1 + n], lo, hi)
            assert_equal(len(copy), n)
            for i in range(n):
                assert_equal(copy[i], model[1 + i])
                assert_equal(mutating[1 + i], copy[i])
            assert_equal(mutating[0], src[0])
            assert_equal(mutating[1 + n], src[1 + n])
        assert_equal(clamped_range[w](src, lo, hi), model)
        var v = SIMD[.int32, w](0)
        for i in range(w):
            v[i] = src[i]
        var r = clamp(v, SIMD[.int32, w](lo), SIMD[.int32, w](hi))
        for i in range(w):
            assert_equal(r[i], model[i])
    assert_equal(src, original)


def test_nan_payloads_signed_zero_and_atomic_bounds() raises:
    var q = bitcast[.float64, 1](UInt64(0x7FF8000000000031))
    var high = inf[.float64]()
    var a: List[Float64] = [q, -0.0, 0.0, 1.0, high, -high, 0.5]
    var low = Float64(0)
    var one = Float64(1)
    assert_true(isnan(q) and is_clamped(q, low, one))
    assert_equal(first_unclamped(a, low, one), 4)
    var expected: List[Float64] = [q, -0.0, 0.0, 1.0, 1.0, 0.0, 0.5]
    comptime for w in [1, 2, 4, 8]:
        assert_equal(first_unclamped[w](a, low, one), 4)
        var copy = clamped_range[w](a, low, one)
        var mutating = a.copy()
        with assert_raises(error=ClampError.invalid_bounds):
            clamp_range[w](mutating, q, one)
        assert_equal(mutating[4], high)
        with assert_raises(error=ClampError.invalid_bounds):
            _ = clamped_range[w](a[:0], one, low)
        clamp_range[w](mutating, low, one)
        for i in range(len(a)):
            var bits = bitcast[.uint64, 1](expected[i])
            assert_equal(bitcast[.uint64, 1](copy[i]), bits)
            assert_equal(bitcast[.uint64, 1](mutating[i]), bits)
    with assert_raises(error=ClampError.invalid_bounds):
        _ = is_clamped(low, low, q)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
