"""A padded Fourier product checked by direct coefficient sums."""

from std.collections import ImmSpan
from std.math import abs, inf, nan, ldexp
from std.memory import bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    ConvolutionPlan,
    linear_convolution,
    FFTError as Failure,
)


def direct(a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) -> List[Float64]:
    if not len(a) or not len(b):
        return List[Float64]()
    var result = List[Float64](length=len(a) + len(b) - 1, fill=0)
    for i in range(len(a)):
        for j in range(len(b)):
            result[i + j] += a[i] * b[j]
    return result^


def signal(n: Int, k: Int) -> List[Float64]:
    var x = List[Float64]()
    for i in range(n):
        x.append(Float64((k * i + i * i + 9) % 29 - 14) / 8)
    return x^


def check(got: ImmSpan[Float64, _], want: ImmSpan[Float64, _]) raises:
    assert_equal(len(got), len(want))
    for j in range(len(got)):
        assert_true(
            abs(got[j] - want[j]) <= 1e-10 * max(Float64(1), abs(want[j]))
        )


def test_padded_products() raises:
    var a = signal(130, 3)
    var b = signal(132, 5)
    comptime for w in [1, 2, 4, 8]:
        var plan = ConvolutionPlan[w](258)
        assert_equal(plan.capacity(), 258)
        for n in [0, 1, 2, 3, 7, 8, 15, 16, 19, 32, 63, 64, 69, 101, 128, 129]:
            for m in [0, 1, 2, 5, 8, 14, 32, 66, 103, 129, 130]:
                var expected = direct(a[1 : n + 1], b[2 : m + 2])
                var got = linear_convolution[w](a[1 : n + 1], b[2 : m + 2])
                check(got, expected)
                check(plan.apply(b[2 : m + 2], a[1 : n + 1]), expected)
                var dst = List[Float64](length=len(expected) + 2, fill=7)
                plan.apply_into(
                    a[1 : n + 1], b[2 : m + 2], dst[1 : len(dst) - 1]
                )
                assert_equal(dst[0], 7.0)
                assert_equal(dst[len(dst) - 1], 7.0)
                check(dst[1 : len(dst) - 1], expected)
    assert_equal(a, signal(130, 3))
    assert_equal(b, signal(132, 5))


def test_impulses_reuse_and_long_tails() raises:
    var p = ConvolutionPlan(8192)
    for n in [4099, 257, 31, 1, 512, 2048, 8191]:
        var x = signal(n, 11)
        var k = List[Float64](length=8193 - n, fill=0)
        k[len(k) - 1] = 1
        var y = p.apply(x, k)
        var expected = List[Float64](length=8192, fill=0)
        for i in range(n):
            expected[len(k) - 1 + i] = x[i]
        check(y, expected)
        k[len(k) - 1] = 0
        for f in p.apply(k, x):
            assert_equal(f, 0.0)


def test_scale_separation_and_singletons() raises:
    var huge = ldexp(Float64(1), Int32(1023))
    var tiny = bitcast[.float64](UInt64(1))
    var a: List[Float64] = [huge, -huge, huge]
    var b: List[Float64] = [tiny, tiny]
    var y = linear_convolution(a, b)
    var expected = direct(a, b)
    for i in range(4):
        assert_true(abs(y[i] - expected[i]) <= 1e-13 * huge * tiny)
    var one: List[Float64] = [1]
    assert_equal(linear_convolution(a, one), a)
    assert_equal(linear_convolution(one, b), b)
    var k: List[Float64] = [1, 2, 1]
    var t = linear_convolution(k, b)
    assert_equal(t, direct(k, b))
    var c: List[Float64] = [0.5, -0.5]
    var z = linear_convolution(c, a)
    var d = direct(c, a)
    for i in range(4):
        assert_true(abs(z[i] - d[i]) <= huge * 1e-13)


def test_checked_writes() raises:
    for size in [-1, 0, 1 << 54]:
        with assert_raises(error=Failure.length):
            _ = ConvolutionPlan(size)
    var p = ConvolutionPlan(3)
    var target: List[Float64] = [1, 2, 3]
    var saved = target.copy()
    var huge: List[Float64] = [1e308, 1e308]
    with assert_raises(error=Failure.overflow):
        p.apply_into(huge, huge, target)
    var one: List[Float64] = [2]
    with assert_raises(error=Failure.overflow):
        p.apply_into(huge, one, target[1:])
    var empty = List[Float64]()
    for bad in [nan[.float64](), inf[.float64]()]:
        var x: List[Float64] = [0, bad]
        assert_equal(linear_convolution(x, empty), empty)
        with assert_raises(error=Failure.nonfinite_input):
            p.apply_into(x, huge, target)
        with assert_raises(error=Failure.nonfinite_input):
            p.apply_into(huge, x, target)
    with assert_raises(error=Failure.length):
        p.apply_into(huge, huge, target[1:])
    with assert_raises(error=Failure.length):
        _ = p.apply(saved, huge)
    assert_equal(target, saved)
    var x: List[Float64] = [1, 2]
    p.apply_into(x, x, target)
    check(target, direct(x, x))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
