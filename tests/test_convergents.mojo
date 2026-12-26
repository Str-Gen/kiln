from std.math import gcd
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    ConvergentBuilder,
    ConvergentError,
    simple_convergents,
)


def test_known_partials_and_limit() raises:
    var history = simple_convergents(355, 113, 10)
    assert_equal(len(history), 3)
    assert_equal(history[0].coefficient, 3)
    assert_equal(history[1].coefficient, 7)
    assert_equal(history[2].coefficient, 16)
    assert_equal(history[1].numerator, 22)
    assert_equal(history[1].denominator, 7)
    var short = simple_convergents(355, 113, 2)
    assert_equal(len(short), 2)
    var negative = simple_convergents(7, -3, 10)
    assert_equal(negative[0].coefficient, -3)
    assert_equal(negative[len(negative) - 1].numerator, -7)
    assert_equal(negative[len(negative) - 1].denominator, 3)


def test_reduced_rationals_and_unimodularity() raises:
    for a in range(-48, 49):
        for b in range(-33, 34):
            if not b:
                continue
            var history = simple_convergents(Int64(a), Int64(b), 32)
            var parallel = simple_convergents[2](Int64(a), Int64(b), 32)
            assert_equal(len(history), len(parallel))
            var p = Int64(1)
            var q = Int64(0)
            for i in range(len(history)):
                var x = history[i]
                assert_equal(x, parallel[i])
                assert_true(x.denominator > 0)
                assert_equal(abs(p * x.denominator - q * x.numerator), Int64(1))
                if i:
                    assert_true(x.coefficient > 0)
                p = x.numerator
                q = x.denominator
            assert_equal(p * Int64(b), q * Int64(a))
            var divisor = gcd(a, b)
            assert_equal(Int(q), abs(b) // divisor)
            assert_equal(Int(p), (a if b > 0 else -a) // divisor)
            if len(history) > 1:
                assert_true(history[len(history) - 1].coefficient > 1)


def test_builder_transactionality() raises:
    var builder = ConvergentBuilder[2]()
    assert_equal(builder.push(0).denominator, 1)
    assert_equal(builder.push(1).numerator, 1)
    var copy = builder.copy()
    with assert_raises(error=ConvergentError.invalid_coefficient):
        _ = builder.push(0)
    with assert_raises(error=ConvergentError.invalid_coefficient):
        _ = builder.push(-1)
    with assert_raises(error=ConvergentError.out_of_range):
        _ = builder.push(Int64.max)
    assert_equal(builder.push(3), copy.push(3))
    assert_equal(len(builder), 3)


def test_extremes() raises:
    assert_equal(simple_convergents(Int64.min, 1, 1)[0].numerator, Int64.min)
    assert_equal(simple_convergents(Int64.min, Int64.min, 2)[0].numerator, 1)
    assert_equal(simple_convergents(0, Int64.min, 1)[0].numerator, 0)
    comptime for width in [1, 2]:
        var partial = simple_convergents[width](Int64.min, -3, 1)
        assert_equal(partial[0].coefficient, Int64(3074457345618258602))
        with assert_raises(error=ConvergentError.out_of_range):
            _ = simple_convergents[width](Int64.min, -3, 10)
        assert_equal(
            simple_convergents[width](Int64.min, -2, 10)[0].numerator,
            Int64(1) << 62,
        )
        assert_equal(
            simple_convergents[width](Int64.min, 3, 10)[1].numerator, Int64.min
        )
        assert_equal(
            simple_convergents[width](-1, Int64.min, 1)[0].numerator, 0
        )
        with assert_raises(error=ConvergentError.out_of_range):
            _ = simple_convergents[width](-1, Int64.min, 10)
    with assert_raises(error=ConvergentError.zero_denominator):
        _ = simple_convergents(1, 0, 1)
    with assert_raises(error=ConvergentError.invalid_budget):
        _ = simple_convergents(1, 2, 0)
    with assert_raises(error=ConvergentError.out_of_range):
        _ = simple_convergents(Int64.min, -1, 1)
    with assert_raises(error=ConvergentError.out_of_range):
        _ = simple_convergents(1, Int64.min, 128)


def test_backward_reconstruction_and_large_limits() raises:
    var seed = UInt64(913201)
    for _ in range(512):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var a = Int64(seed >> 1)
        seed = seed * 6364136223846793005 + 1442695040888963407
        var b = Int64((seed >> 1) | 1)
        if seed & 0x10000:
            a = -a
        var history = simple_convergents[2](a, b, Int.max)
        for i in range(len(history)):
            var p = history[i].coefficient
            var q = Int64(1)
            for k in reversed(range(i)):
                p, q = p * history[k].coefficient + q, p
            assert_equal(history[i].numerator, p)
            assert_equal(history[i].denominator, q)
        var last = history[len(history) - 1]
        var divisor = gcd(Int(a), Int(b))
        assert_equal(last.numerator, a // Int64(divisor))
        assert_equal(last.denominator, b // Int64(divisor))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
