"""Error diagnostics in relative and machine epsilon units."""

from std.math import inf, isclose, isfinite, isnan, ldexp, nan, nextafter, ulp
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    SpecialFunctionError as Failure,
    epsilon_difference,
    epsilon_difference_many,
    relative_difference,
    relative_difference_many,
)


def reference(a: Float64, b: Float64) -> Float64:
    if a == b:
        return 0
    if isnan(a) or isnan(b) or not isfinite(a) or not isfinite(b):
        return Float64.max_finite
    if (a < 0 and b > 0) or (a > 0 and b < 0):
        return Float64.max_finite
    var floor = ldexp(Float64(1), Int32(-1022))
    var x = max(abs(a), floor)
    var y = max(abs(b), floor)
    var r = max(abs((x - y) / x), abs((y - x) / y))
    return r if isfinite(r) else Float64.max_finite


def test_special_pairs() raises:
    var unit = bitcast[.float64](UInt64(1))
    var floor = ldexp(Float64(1), Int32(-1022))
    var top = Float64.max_finite
    var infinity = inf[.float64]()
    var values: List[Float64] = [
        -0.0,
        0,
        unit,
        -unit,
        floor - unit,
        -floor,
        floor,
        floor + unit,
        -2 * floor,
        2 * floor,
        -1,
        1,
        1.25,
        3,
        1e-300,
        -1e-300,
        1e300,
        -top,
        top,
        infinity,
        -infinity,
        nan[.float64](),
        -nan[.float64](),
        bitcast[.float64](UInt64(0x7FF0000000000001)),
    ]
    for a in values:
        for b in values:
            var expected = reference(a, b)
            var eps = min(expected / ulp(Float64(1)), top)
            assert_equal(relative_difference(a, b), expected)
            assert_equal(relative_difference(b, a), expected)
            assert_equal(epsilon_difference(a, b), eps)
            assert_equal(epsilon_difference(b, a), eps)
            assert_true(isfinite(eps))
            if expected == 0:
                assert_equal(
                    bitcast[.uint64](relative_difference(a, b)), UInt64(0)
                )


def test_units_and_saturation() raises:
    var top = Float64.max_finite
    var eps = ulp(Float64(1))
    var edge = top * eps
    assert_equal(
        epsilon_difference(1, nextafter(Float64(1), Float64(2))), Float64(1)
    )
    assert_equal(epsilon_difference(1, edge), top)
    assert_equal(epsilon_difference(1, nextafter(edge, top)), top)
    assert_equal(
        epsilon_difference(1, nextafter(edge, Float64(0))),
        nextafter(top, Float64(0)),
    )
    assert_equal(relative_difference(top, 0.5), top)
    assert_equal(relative_difference(0.5, 0.625), Float64(0.25))
    assert_equal(relative_difference(0, -0.0), Float64(0))


def test_stdlib_thresholds() raises:
    for exponent in range(-900, 901, 37):
        var x = ldexp(Float64(1), Int32(exponent))
        for n in range(17):
            var y = x + Float64(n) * ulp(x)
            for k in [0, 1, 4, 8, 16]:
                var tol = Float64(k) * ulp(Float64(1))
                assert_equal(
                    relative_difference(x, y) <= tol,
                    isclose[symmetrical=False](y, x, atol=0, rtol=tol),
                )
                assert_equal(epsilon_difference(-y, -x), Float64(n))


def test_batch_tails() raises:
    var a: List[Float64] = [0]
    var b: List[Float64] = [0, 1]
    var state = UInt64(20261230)
    for i in range(4097):
        state = state * 6364136223846793005 + 1442695040888963407
        var x = bitcast[.float64](state)
        state = state * 6364136223846793005 + 1442695040888963407
        var y = bitcast[.float64](state)
        if i % 23 == 0:
            x = inf[.float64]()
            y = x if i % 2 == 0 else -x
        if i % 29 == 0:
            y = nan[.float64]()
        if i % 31 == 0:
            x = -0.0
        a.append(x)
        b.append(y)
    for n in [0, 1, 2, 3, 5, 7, 8, 9, 15, 16, 17, 4097]:
        comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
            var r = relative_difference_many[w](a[1 : n + 1], b[2 : n + 2])
            var e = epsilon_difference_many[w](a[1 : n + 1], b[2 : n + 2])
            assert_equal(len(r), n)
            assert_equal(len(e), n)
            for j in range(n):
                assert_equal(r[j], reference(a[j + 1], b[j + 2]))
                assert_equal(e[j], epsilon_difference(a[j + 1], b[j + 2]))
    with assert_raises(error=Failure.length_mismatch()):
        _ = relative_difference_many[4](a, b)
    with assert_raises(error=Failure.length_mismatch()):
        _ = epsilon_difference_many[1](b, a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
