from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, inf, nan
from std.memory import ArcPointer
from datastructures import (
    safeguarded_newton,
    safeguarded_root,
    RootStatus,
    RootStep,
    RootError,
    NewtonStep,
    HalleyStep,
)


def _f(x: Float64) -> Tuple[Float64, Float64]:
    return x * x - 2, 2 * x


def test_known_and_guard() raises:
    var result = safeguarded_newton(_f, 0, 2)
    assert_true(result.lower <= sqrt(2.0) <= result.upper)
    assert_equal(result.status, RootStatus.converged)
    assert_true(abs(result.estimate() - sqrt(2.0)) < 1e-11)
    var fallback = safeguarded_newton(
        lambda (x: Float64): (x - 0.125, Float64(0)), -1, 1
    )
    assert_equal(fallback.estimate(), 0.125)
    var invalid_derivative = safeguarded_newton(
        lambda (x: Float64): (x - 0.125, nan[.float64]()), -1, 1
    )
    assert_equal(invalid_derivative.estimate(), 0.125)


def test_budget_and_invalid() raises:
    var result = safeguarded_newton(_f, 0, 2, max_evaluations=2)
    assert_equal(result.status, RootStatus.budget_exhausted)
    assert_equal(result.evaluations, 2)
    assert_equal(result.lower, 0.0)
    assert_equal(result.upper, 2.0)
    with assert_raises():
        _ = safeguarded_newton(_f, 2, 3)
    with assert_raises():
        _ = safeguarded_newton(_f, 0, 2, relative=-1)
    with assert_raises():
        _ = safeguarded_newton(
            lambda (x: Float64): (inf[.float64](), Float64(1)), 0, 1
        )


def test_closure_and_repeated() raises:
    for i in range(-16, 17):
        var root = Float64(i) / 8
        var f = lambda (x: Float64) {imm root}: (
            (x - root) * (1 + x * x),
            1 + 3 * x * x - 2 * root * x,
        )
        var result = safeguarded_newton(f, root - 0.5, root + 1)
        assert_equal(result.status, RootStatus.converged)
        assert_true(abs(result.estimate() - root) < 1e-10)
    var repeated = safeguarded_newton(
        lambda (x: Float64): (
            (x - 0.25) * (x - 0.25) * (x - 0.25),
            3 * (x - 0.25) * (x - 0.25),
        ),
        -1,
        1,
        max_evaluations=256,
    )
    assert_true(abs(repeated.estimate() - 0.25) < 1e-10)


struct _MidpointOnly(RootStep):
    comptime Sample = Float64

    @staticmethod
    def value(sample: Float64) -> Float64:
        return sample

    @staticmethod
    def propose(x: Float64, sample: Float64) -> Float64:
        return inf[.float64]()


def test_halley_and_user_policy() raises:
    var ordinary = safeguarded_root[NewtonStep](_f, 0, 2)
    var halley = safeguarded_root[HalleyStep](
        lambda (x: Float64): (x * x - 2, 2 * x, Float64(2)), 0, 2
    )
    var split = safeguarded_root[_MidpointOnly](
        lambda (x: Float64): x * x - 2, 0, 2
    )
    for result in [ordinary, halley, split]:
        assert_equal(result.status, RootStatus.converged)
        assert_true(result.lower <= sqrt(2.0) <= result.upper)
        assert_true(abs(result.estimate() - sqrt(2.0)) < 1e-11)
    assert_true(split.evaluations <= 44)
    assert_true(halley.evaluations < split.evaluations)
    assert_equal(
        HalleyStep.propose(1, (Float64(2), Float64(0.5), Float64(5))), -3.0
    )
    assert_equal(
        HalleyStep.propose(1, (Float64(2), Float64(0.5), nan[.float64]())), -3.0
    )


def test_evaluation_count_and_typed_errors() raises:
    var calls = ArcPointer(List[Float64]())

    def wrong(x: Float64) {imm calls} -> Tuple[Float64, Float64]:
        calls[].append(x)
        return x * x - 2, -1e210

    with assert_raises(error=RootError.invalid_budget):
        _ = safeguarded_newton(wrong, 0, 2, max_evaluations=-1)
    with assert_raises(error=RootError.invalid_tolerance):
        _ = safeguarded_newton(wrong, 0, 2, absolute=0, relative=0)
    assert_equal(len(calls[]), 0)
    var result = safeguarded_newton(wrong, 0, 2, max_evaluations=7)
    assert_equal(result.status, RootStatus.budget_exhausted)
    assert_equal(result.evaluations, 7)
    assert_equal(len(calls[]), 7)
    assert_true(result.lower <= sqrt(2.0) <= result.upper)
    assert_true(result.upper - result.lower <= 1.0)
    for x in calls[]:
        assert_true(0 <= x <= 2)
    with assert_raises(error=RootError.nonfinite_value):
        _ = safeguarded_newton(
            lambda (x: Float64): (
                x if abs(x) == 1 else nan[.float64](),
                Float64(1),
            ),
            -1,
            1,
        )


def test_safeguarded_contraction() raises:
    # Each proposal makes just one representable step. The fourth call
    # in a cycle must bisect if the bracket is still too wide.
    var result = safeguarded_newton(
        lambda (x: Float64): (x * x - 2, Float64(1e250)),
        0,
        2,
        max_evaluations=130,
        absolute=1e-8,
        relative=0,
    )
    assert_equal(result.status, RootStatus.converged)
    assert_true(result.upper - result.lower <= 1e-8)
    assert_true(result.lower <= sqrt(2.0) <= result.upper)


def test_nonmonotone_curve_with_remote_root() raises:
    # The midpoint is near a local extremum when t is large. The only
    # zero is t since the remaining factor is strictly positive.
    for k in range(117, 129):
        var t = Float64(k) / 17
        var first = safeguarded_newton(
            lambda (x: Float64) {imm t}: (
                (x - t) * (1 + x * x),
                1 + 3 * x * x - 2 * x * t,
            ),
            -1,
            10,
        )
        var second = safeguarded_root[HalleyStep](
            lambda (x: Float64) {imm t}: (
                (x - t) * (1 + x * x),
                1 + 3 * x * x - 2 * x * t,
                6 * x - 2 * t,
            ),
            -1,
            10,
        )
        for result in [first, second]:
            assert_equal(result.status, RootStatus.converged)
            assert_true(result.lower <= t <= result.upper)
            assert_true(abs(result.estimate() - t) <= 1e-11)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
