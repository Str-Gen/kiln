from std.memory import ArcPointer
from std.math import exp, log, sin, cos, inf, nan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    adaptive_difference,
    adaptive_differences,
    DifferenceFunction,
    DifferenceStatus,
    DifferenceError,
)
from datastructures import central_difference


struct _Sin(DifferenceFunction):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return sin(x)


@fieldwise_init
struct _Quartic(DifferenceFunction):
    var constant: Float64

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return ((x * x - 3) * x + 7) * x + self.constant


def _close(a: Float64, b: Float64, eps: Float64 = 1e-10) raises:
    assert_true(abs(a - b) <= eps * (1 + abs(b)))


def test_centered_polynomials_and_previous_difference() raises:
    for i in range(-16, 17):
        var x = Float64(i) / 8
        var baseline = central_difference(
            lambda (z: Float64): z * z, x, step=0.125
        )
        var a = adaptive_difference[2](
            lambda (z: Float64): z * z, x, step=0.125
        )
        assert_equal(a.value, baseline.value)
        assert_equal(a.evaluations, 4)
        assert_equal(a.status, DifferenceStatus.tolerance_met)
        comptime for p in [4, 6, 8]:
            var b = adaptive_difference[p](_Quartic(3), x, step=0.125)
            _close(b.value, 4 * x * x * x - 6 * x + 7)
            assert_equal(b.evaluations, p + 2)
            assert_true(b.error >= 0)


def test_error_estimate_and_refinement() raises:
    comptime for p in [2, 4, 6, 8]:
        var coarse = adaptive_difference[p](
            lambda (z: Float64): exp(z),
            0.5,
            step=0.5,
            abs_tol=1e-12,
            rel_tol=0,
            max_evaluations=p + 2,
        )
        assert_equal(coarse.status, DifferenceStatus.budget_exhausted)
        assert_equal(coarse.evaluations, p + 2)
        assert_true(coarse.error > 0)
        var fine = adaptive_difference[p](
            lambda (z: Float64): exp(z),
            0.5,
            step=0.5,
            abs_tol=1e-10,
            rel_tol=0,
            max_evaluations=160,
        )
        assert_equal(fine.status, DifferenceStatus.tolerance_met)
        assert_true(fine.step < coarse.step)
        assert_true(fine.error < coarse.error)
        assert_true(fine.evaluations > coarse.evaluations)
        assert_true(fine.evaluations <= 160)
        _close(fine.value, exp(Float64(0.5)))
    var at_limit = adaptive_difference[4](
        lambda (z: Float64): z * z,
        1,
        step=2.220446049250313e-16,
        abs_tol=0,
        rel_tol=0,
        max_evaluations=18,
    )
    assert_equal(at_limit.status, DifferenceStatus.step_limit)
    assert_equal(at_limit.evaluations, 6)


def test_one_sided_stays_on_domain() raises:
    comptime for p in [2, 4, 6, 8]:
        var forward = adaptive_difference[p, 1](
            lambda (x: Float64): log(1 + x) if x >= 0 else nan[DType.float64](),
            0.0,
            step=0.125,
            abs_tol=1e-8,
            rel_tol=0,
        )
        _close(forward.value, 1, 1e-8)
        var backward = adaptive_difference[p, -1](
            lambda (x: Float64): exp(x) if x <= 0 else nan[DType.float64](),
            0.0,
            step=0.125,
            abs_tol=1e-8,
            rel_tol=0,
        )
        _close(backward.value, 1, 1e-8)
        assert_equal(forward.status, DifferenceStatus.tolerance_met)
        assert_equal(backward.status, DifferenceStatus.tolerance_met)


def test_vector_policies_and_scalar_tails() raises:
    for i in range(-8, 9):
        var x = Float64(i) / 8
        comptime for side in [-1, 0, 1]:
            var a = adaptive_difference[6, side](
                lambda (v: Float64): sin(v),
                x,
                step=0.125,
                abs_tol=1e-9,
                rel_tol=0,
            )
            _close(a.value, cos(x), 1e-9)
            comptime for width in [1, 2, 4, 8]:
                var b = adaptive_difference[6, side, width](
                    _Sin(), x, step=0.125, abs_tol=1e-9, rel_tol=0
                )
                _close(a.value, b.value, 1e-10)
                _close(b.value, cos(x), 1e-9)
                assert_equal(b.status, DifferenceStatus.tolerance_met)
        var q = adaptive_difference[4, 0, 4](_Quartic(10), x, step=0.5)
        _close(q.value, 4 * x * x * x - 6 * x + 7)
        assert_equal(q.evaluations, 6)


def test_default_step_and_range() raises:
    var r = adaptive_difference(lambda (x: Float64): sin(x), 0.25)
    _close(r.value, cos(Float64(0.25)))
    assert_true(r.step > 0)
    var f = adaptive_difference[8](lambda (x: Float64): Float64(1e300), 1e16)
    assert_equal(f.value, 0.0)
    assert_true(f.error > 0)


def test_failures() raises:
    comptime E = DifferenceError
    with assert_raises(error=E.nonfinite_input):
        _ = adaptive_difference(_Sin(), inf[DType.float64]())
    with assert_raises(error=E.invalid_budget):
        _ = adaptive_difference[8](_Sin(), 0, max_evaluations=9)
    with assert_raises(error=E.invalid_tolerance):
        _ = adaptive_difference(_Sin(), 0, rel_tol=-1)
    with assert_raises(error=E.invalid_tolerance):
        _ = adaptive_difference(_Sin(), 0, abs_tol=nan[DType.float64]())
    with assert_raises(error=E.invalid_step):
        _ = adaptive_difference(_Sin(), 0, step=-1)
    with assert_raises(error=E.invalid_step):
        _ = adaptive_difference(_Sin(), 1e30, step=1)
    with assert_raises(error=E.invalid_step):
        _ = adaptive_difference(_Sin(), 1e308, step=1e308)
    with assert_raises(error=E.nonfinite_sample):
        _ = adaptive_difference(lambda (x: Float64): nan[DType.float64](), 0)
    with assert_raises(error=E.nonfinite_result):
        _ = adaptive_difference(
            lambda (x: Float64): Float64(1e308) if x > 0 else Float64(-1e308),
            0,
            step=0.5,
        )


def test_grid_resolution_and_callback_counts() raises:
    var calls = ArcPointer(Int(0))

    var outer = ArcPointer(Float64(0))

    def identity(x: Float64) {imm calls, imm outer} -> Float64:
        calls[] += 1
        if calls[] == 7:
            outer[] = x
        return x

    # Three ulps at the center. The next steps round to two and
    # one ulp respectively. All four nodes must stay distinct.
    var ulp = Float64(2.220446049250313e-16)
    var a = adaptive_difference[2](
        identity, 1.0, step=3 * ulp, abs_tol=0, rel_tol=0, max_evaluations=24
    )
    assert_equal(a.evaluations, 12)
    assert_equal(outer[], 1 + 4 * ulp)
    assert_equal(a.status, DifferenceStatus.step_limit)
    assert_equal(calls[], a.evaluations)
    assert_equal(a.value, 1.0)
    with assert_raises(error=DifferenceError.invalid_step):
        _ = adaptive_difference[4](identity, 1, step=ulp / 4)
    assert_equal(calls[], a.evaluations)
    var b = adaptive_difference[4](
        identity, 1, step=0.25, abs_tol=0, rel_tol=0, max_evaluations=13
    )
    assert_equal(calls[], a.evaluations + 12)
    assert_equal(b.status, DifferenceStatus.budget_exhausted)
    assert_equal(b.evaluations, 12)

    def failed(x: Float64) {imm calls} -> Float64:
        calls[] += 1
        return nan[DType.float64]() if x < 0 else x

    with assert_raises(error=DifferenceError.nonfinite_sample):
        _ = adaptive_difference[8](failed, 0)
    assert_equal(calls[], a.evaluations + 14)


def test_many_independent_stops_and_tails() raises:
    for size in range(26):
        var points = List[Float64]()
        points.append(nan[DType.float64]())
        for i in range(size):
            points.append(Float64((i * 37) % 109 - 55) / 8)
        points.append(inf[DType.float64]())
        var x = Span(points)[1 : size + 1]
        comptime for side in [-1, 0, 1]:
            comptime for width in [1, 2, 4, 8]:
                var batch = adaptive_differences[4, side, width](
                    _Sin(),
                    x,
                    step=0.25,
                    abs_tol=1e-8,
                    rel_tol=0,
                    max_evaluations=48,
                )
                assert_equal(len(batch), size)
                for i in range(size):
                    var single = adaptive_difference[4, side](
                        _Sin(),
                        x[i],
                        step=0.25,
                        abs_tol=1e-8,
                        rel_tol=0,
                        max_evaluations=48,
                    )
                    _close(batch[i].value, single.value, 1e-10)
                    assert_equal(batch[i].step, single.step)
                    assert_equal(batch[i].evaluations, single.evaluations)
                    assert_equal(batch[i].status, single.status)
                    _close(batch[i].error, single.error, 1e-10)


def test_many_step_limits_and_errors() raises:
    var points: List[Float64] = [0, 1, 1e15, 3.0, 1e10, 1e14, 0.5, -1]
    var batch = adaptive_differences[4, 0, 8](
        _Quartic(2), points, step=0.25, abs_tol=0, rel_tol=0, max_evaluations=72
    )
    assert_equal(batch[2].status, DifferenceStatus.step_limit)
    assert_equal(batch[0].status, DifferenceStatus.budget_exhausted)
    for i in range(len(points)):
        var scalar = adaptive_difference[4](
            _Quartic(2),
            points[i],
            step=0.25,
            abs_tol=0,
            rel_tol=0,
            max_evaluations=72,
        )
        assert_equal(batch[i].status, scalar.status)
        assert_equal(batch[i].evaluations, scalar.evaluations)
        assert_equal(batch[i].value, scalar.value)
        assert_equal(batch[i].step, scalar.step)
        assert_equal(batch[i].error, scalar.error)
    points[2] = nan[DType.float64]()
    with assert_raises(error=DifferenceError.nonfinite_input):
        _ = adaptive_differences[4, 0, 8](_Sin(), points)
    with assert_raises(error=DifferenceError.invalid_budget):
        _ = adaptive_differences[4, 0, 4](
            _Sin(), Span(points)[:0], max_evaluations=1
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
