from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, inf, nan
from std.memory import ArcPointer
from datastructures import (
    continued_fraction_b,
    continued_fraction_a,
    SeriesStatus,
    SeriesError,
)


def _term(i: Int) -> Tuple[Float64, Float64]:
    return Float64(1 + i % 3), Float64(2 + i % 4)


def test_bottom_up_integer_model() raises:
    for size in range(1, 19):
        # Build each nested rational from its innermost denominator.
        var num = 2 + (size - 1) % 4
        var den = 1
        for k in reversed(range(1, size)):
            var tmp = (2 + (k - 1) % 4) * num + (1 + k % 3) * den
            den = num
            num = tmp
        var base = continued_fraction_b(_term, size, relative=0)
        var vec = continued_fraction_b[2](_term, size, relative=0)
        assert_equal(base.status, SeriesStatus.budget_exhausted)
        assert_equal(base.value, vec.value)
        assert_equal(base.terms, size)
        assert_equal(vec.terms, size)
        assert_equal(base.value, Float64(num) / Float64(den))
        var a = continued_fraction_a[2](_term, size, relative=0)
        assert_equal(a.value, Float64(den) / Float64(num))


def test_tolerance_and_budget() raises:
    var count = ArcPointer(Int(0))

    def ones(i: Int) {imm count} -> Tuple[Float64, Float64]:
        count[] += 1
        return Float64(1), Float64(1)

    var result = continued_fraction_b[2](ones, 64)
    assert_equal(count[], result.terms)
    assert_equal(result.status, SeriesStatus.tolerance_met)
    assert_true(result.indicator <= 1e-14 * abs(result.value))
    assert_true(abs(result.value - (1 + sqrt(Float64(5))) / 2) < 1e-14)
    count[] = 0
    var limited = continued_fraction_b(ones, 3)
    assert_equal(count[], 3)
    assert_equal(limited.status, SeriesStatus.budget_exhausted)
    assert_equal(limited.value, 1.5)
    count[] = 0
    with assert_raises(error=SeriesError.invalid_budget()):
        _ = continued_fraction_b(ones, 0)
    with assert_raises(error=SeriesError.invalid_tolerance()):
        _ = continued_fraction_a(ones, 4, relative=-1)
    with assert_raises(error=SeriesError.invalid_tolerance()):
        _ = continued_fraction_a(ones, 4, absolute=nan[DType.float64]())
    assert_equal(count[], 0)


def test_zero_denominators_and_negative_terms() raises:
    def zero(i: Int) -> Tuple[Float64, Float64]:
        return (Float64(1), Float64(i))

    assert_equal(continued_fraction_b(zero, 1).value, 0.0)
    with assert_raises(error=SeriesError.singular_fraction(0)):
        _ = continued_fraction_a(zero, 1)
    assert_equal(continued_fraction_a(zero, 2).value, 1.0)

    def cancel(i: Int) -> Tuple[Float64, Float64]:
        return (Float64(-1), Float64(1))

    with assert_raises(error=SeriesError.singular_fraction(1)):
        _ = continued_fraction_a(cancel, 2, relative=0)
    assert_equal(continued_fraction_a(cancel, 3, relative=0).value, 0.0)
    assert_equal(continued_fraction_b(cancel, 2, relative=0).value, 0.0)
    with assert_raises(error=SeriesError.singular_fraction(2)):
        _ = continued_fraction_b(cancel, 3, relative=0)


def test_nonfinite_and_extreme_scale() raises:
    with assert_raises(error=SeriesError.nonfinite_term(2)):
        _ = continued_fraction_b(
            lambda (i: Int): (
                Float64(1),
                inf[DType.float64]() if i == 2 else Float64(1),
            ),
            8,
        )
    with assert_raises(error=SeriesError.nonfinite_term(0)):
        _ = continued_fraction_a(
            lambda (i: Int): (nan[DType.float64](), Float64(1)), 1
        )

    def ones(i: Int) -> Tuple[Float64, Float64]:
        return (Float64(1), Float64(1))

    var long = continued_fraction_b[2](ones, 4096, relative=0)
    assert_equal(long.terms, 4096)
    assert_true(abs(long.value - (1 + sqrt(Float64(5))) / 2) < 2e-14)

    def big(i: Int) -> Tuple[Float64, Float64]:
        return (Float64(1), Float64(1e230))

    assert_equal(continued_fraction_b(big, 2, relative=0).value, Float64(1e230))


def test_range_and_recovery() raises:
    var tiny = bitcast[DType.float64](UInt64(1))

    def extreme(i: Int) {imm tiny} -> Tuple[Float64, Float64]:
        if i == 0:
            return Float64(1), tiny
        return Float64(1), Float64(1)

    comptime for width in [1, 2]:
        with assert_raises(error=SeriesError.arithmetic_range(0)):
            _ = continued_fraction_a[width](extreme, 1)
        var r = continued_fraction_a[width](extreme, 2)
        assert_equal(r.value, 1.0)
        assert_equal(r.indicator, inf[DType.float64]())

        def scaled(i: Int) {imm tiny} -> Tuple[Float64, Float64]:
            return tiny, Float64.max_finite

        with assert_raises(error=SeriesError.arithmetic_range(0)):
            _ = continued_fraction_a[width](scaled, 1)
        with assert_raises(error=SeriesError.arithmetic_range(1)):
            _ = continued_fraction_a[width](scaled, 2)
        with assert_raises(error=SeriesError.singular_fraction(1)):
            _ = continued_fraction_b[width](
                lambda (i: Int): (Float64(0), Float64(0)), 2
            )
        var tiny_ratio = continued_fraction_a[width](
            lambda (i: Int): (
                Float64(1),
                Float64.max_finite if not i else Float64(1),
            ),
            2,
        )
        assert_true(tiny_ratio.value > 0)
        assert_equal(tiny_ratio.value, Float64(1) / Float64.max_finite)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
