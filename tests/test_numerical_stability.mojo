"""Exact integer sums, extreme scales and analytic derivatives."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, isfinite
from datastructures import (
    CompensatedSum,
    NumericError,
)


def test_severe_cancellation() raises:
    for size in [1, 2, 7, 17, 257, 4097]:
        var values = List[Float64]()
        var expected = 0
        for i in range(size):
            var v = (i * 17) % 19 - 8
            values.append(Float64(1 << 58))
            values.append(Float64(v) / 16)
            values.append(-Float64(1 << 58))
            expected += v
        var a = CompensatedSum()
        assert_equal(a.value(), Float64(0))
        for x in values:
            a.add(x)
        assert_equal(a.value(), Float64(expected) / 16)
        for width in [1, 2, 3, 7, 32, 127]:
            var merged = CompensatedSum()
            for start in range(0, len(values), width):
                var part = CompensatedSum()
                for j in range(start, min(start + width, len(values))):
                    part.add(values[j])
                var saved = part.value()
                merged.merge(part)
                assert_equal(part.value(), saved)
            assert_equal(merged.value(), a.value())
        a.reset()
        assert_equal(a.value(), Float64(0))


def test_sum_merge_preserves_hidden_correction() raises:
    var a = CompensatedSum()
    var b = CompensatedSum()
    a.add(-1e100)
    b.add(1e100)
    b.add(1)
    a.merge(b)
    assert_equal(a.value(), Float64(1))
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=NumericError.nonfinite):
            a.add(x)
        assert_equal(a.value(), Float64(1))
    a.add(1.7e308)
    var copy = a.copy()
    with assert_raises(error=NumericError.overflow):
        a.merge(copy)
    assert_equal(a.value(), copy.value())
    a.add(-1.7e308)
    assert_equal(a.value(), Float64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
