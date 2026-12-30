"""Exact ratios, finite-difference budgets and first-order jets."""

from std.math import exp, inf, isnan, nan, nextafter
from std.memory import ArcPointer, bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BigRational,
    DifferenceError,
    DifferenceStatus,
    DifferentiationError,
    JetFunction,
    TaylorJet,
    adaptive_difference,
    evaluation_condition_number,
    jet_condition_numbers,
    jet_derivatives,
    relative_condition_number,
)


struct _Power[degree: Int](JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        var result = x.copy()
        comptime for _ in range(Self.degree - 1):
            result = result * x
        return result^


struct _NaturalLog(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        return x.log()


def _word(mut s: UInt64) -> Float64:
    s = s * 6364136223846793005 + 1442695040888963407
    var raw = s
    if ((raw >> 52) & 2047) == 2047:
        raw ^= UInt64(1) << 52
    return bitcast[.float64](raw)


def test_ratio_against_exact_rationals() raises:
    var s = UInt64(20261230)
    for _ in range(512):
        var x = _word(s)
        var v = _word(s)
        var d = _word(s)
        var num = BigRational.from_float64(x) * BigRational.from_float64(d)
        var expected = abs((num / BigRational.from_float64(v)).to_float64())
        assert_equal(relative_condition_number(x, v, d), expected)


def test_extreme_ratios_and_zeros() raises:
    var top = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    assert_equal(relative_condition_number(top, top, -top), top)
    assert_equal(relative_condition_number(-tiny, tiny, tiny), tiny)
    assert_equal(relative_condition_number(tiny, 2, 1), Float64(0))
    assert_equal(relative_condition_number(3 * tiny, 2, 1), 2 * tiny)
    assert_equal(
        relative_condition_number(tiny, 2, nextafter(Float64(1), top)), tiny
    )
    assert_equal(relative_condition_number(top, tiny, top), inf[.float64]())
    assert_equal(relative_condition_number(-1, -0.0, -2), inf[.float64]())
    assert_true(isnan(relative_condition_number(0, -0.0, 1)))
    assert_true(isnan(relative_condition_number(-1, 0, -0.0)))
    assert_equal(relative_condition_number(0, 1, 2), Float64(0))
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=DifferenceError.nonfinite_input):
            _ = relative_condition_number(bad, 1, 1)
        with assert_raises(error=DifferenceError.nonfinite_input):
            _ = relative_condition_number(1, bad, 1)
        with assert_raises(error=DifferenceError.nonfinite_input):
            _ = relative_condition_number(1, 1, bad)


def test_powers_and_stencils() raises:
    def square(t: Float64) -> Float64:
        return t * t

    comptime for order in [2, 4, 6, 8]:
        comptime for side in [-1, 0, 1]:
            for x in [Float64(-2), -0.5, 0.25, 4]:
                var r = evaluation_condition_number[order, side](
                    square, x, step=0.0625, max_evaluations=order + 3
                )
                var d = adaptive_difference[order, side](
                    square, x, step=0.0625, max_evaluations=order + 2
                )
                assert_equal(r.function_value, x * x)
                assert_equal(r.derivative.value, d.value)
                assert_equal(r.derivative.status, d.status)
                assert_equal(r.evaluations, order + 3)
                assert_true(abs(r.value - 2) < 1e-11)
    for x in [Float64(-2), -1, 0.5, 1.5]:
        var r = evaluation_condition_number(
            lambda (t: Float64): t * t * t * t * t, x
        )
        assert_true(abs(r.value - 5) < 1e-9)
        assert_true(r.evaluations <= 129)


def test_call_count_and_order() raises:
    var trace = ArcPointer(List[Float64]())

    def observe(x: Float64) {imm trace} -> Float64:
        trace[].append(x)
        return exp(x)

    for budget in [Int.min, 0, 6]:
        with assert_raises(error=DifferenceError.invalid_budget):
            _ = evaluation_condition_number[4](
                observe, 1, max_evaluations=budget
            )
    with assert_raises(error=DifferenceError.invalid_tolerance):
        _ = evaluation_condition_number(observe, 1, rel_tol=-1)
    with assert_raises(error=DifferenceError.nonfinite_input):
        _ = evaluation_condition_number(observe, inf[.float64]())
    assert_equal(len(trace[]), 0)
    var r = evaluation_condition_number[4](
        observe, 1, step=0.5, abs_tol=0, rel_tol=0, max_evaluations=14
    )
    assert_equal(r.evaluations, 13)
    assert_equal(r.derivative.status, DifferenceStatus.budget_exhausted)
    assert_equal(len(trace[]), r.evaluations)
    assert_equal(trace[][0], Float64(1))
    assert_equal(trace[][1], Float64(1.5))
    assert_equal(trace[][2], Float64(0.5))
    with assert_raises(error=DifferenceError.nonfinite_sample):
        _ = evaluation_condition_number(
            lambda (t: Float64): nan[.float64]() if t == 1 else t, 1
        )
    with assert_raises(error=DifferenceError.nonfinite_sample):
        _ = evaluation_condition_number(
            lambda (t: Float64): t if t == 1 else nan[.float64](), 1
        )


def test_jet_batches() raises:
    var xs: List[Float64] = [nan[.float64]()]
    for i in range(-16, 17):
        xs.append(Float64(i) / 8)
    xs.append(nan[.float64]())
    comptime for degree in [1, 2, 5]:
        comptime F = _Power[degree]
        var ds = jet_derivatives[1, 1, F](xs[1:34])
        var vs = jet_derivatives[0, 1, F](xs[1:34])
        for n in [0, 1, 2, 3, 7, 8, 9, 16, 17, 31, 32, 33]:
            comptime for w in [1, 2, 4, 8, simd_width_of[Float64]()]:
                var rs = jet_condition_numbers[F, w](xs[1 : n + 1])
                assert_equal(len(rs), n)
                for i in range(n):
                    if i == 16:
                        assert_true(isnan(rs[i]))
                    else:
                        assert_equal(rs[i], Float64(degree))
                        assert_equal(
                            rs[i],
                            relative_condition_number(xs[i + 1], vs[i], ds[i]),
                        )
    with assert_raises(error=DifferentiationError.nonfinite_input()):
        _ = jet_condition_numbers[_Power[2], 4](xs)
    with assert_raises(error=DifferentiationError.domain_error()):
        _ = jet_condition_numbers[_NaturalLog, 4](xs[1:4])
    var ys: List[Float64] = [1, 1, 1, Float64.max_finite]
    with assert_raises(error=DifferentiationError.nonfinite_result()):
        _ = jet_condition_numbers[_Power[2], 4](ys)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
