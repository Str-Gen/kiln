from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import sqrt, inf, nan, nextafter
from std.memory import ArcPointer, bitcast
from datastructures import toms748_solve, RootStatus, RootError


def _f(x: Float64) -> Float64:
    return x * x - 2


def _scaled(x: Float64) -> Float64:
    return (x - 0.125) * 1e300


def test_known_brackets() raises:
    var result = toms748_solve(_f, 0, 2)
    assert_equal(result.status, RootStatus.converged)
    assert_true(result.lower <= sqrt(2.0) <= result.upper)
    assert_true(abs(result.estimate() - sqrt(2.0)) < 1e-11)
    assert_true(result.lower_value <= 0 <= result.upper_value)
    assert_true(result.evaluations <= 128)
    result = toms748_solve(_scaled, -1, 1)
    assert_equal(result.estimate(), 0.125)
    var repeated = toms748_solve(
        lambda (x: Float64): (x - 0.25) * (x - 0.25) * (x - 0.25),
        -1,
        1,
        max_evaluations=256,
    )
    assert_equal(repeated.status, RootStatus.converged)
    assert_true(abs(repeated.estimate() - 0.25) < 1e-10)


def test_budget_and_invalid() raises:
    var r = toms748_solve(_f, 0, 2, max_evaluations=2)
    assert_equal(r.status, RootStatus.budget_exhausted)
    assert_equal(r.evaluations, 2)
    assert_equal(r.lower, 0.0)
    assert_equal(r.upper, 2.0)
    var exact = toms748_solve(lambda (x: Float64): x, 0, 1)
    assert_equal(exact.lower, 0.0)
    assert_equal(exact.upper, 0.0)
    with assert_raises():
        _ = toms748_solve(_f, 2, 0)
    with assert_raises():
        _ = toms748_solve(_f, 2, 3)
    with assert_raises():
        _ = toms748_solve(_f, 0, 2, absolute=-1)
    with assert_raises():
        _ = toms748_solve(lambda (x: Float64): inf[.float64](), 0, 1)


def test_parameterized_closure() raises:
    for i in range(-32, 33):
        var root = Float64(i) / 8
        var f = lambda (x: Float64) {imm root}: (x - root) * (1 + x * x)
        var result = toms748_solve(f, root - 0.5, root + 1)
        assert_equal(result.status, RootStatus.converged)
        assert_true(abs(result.estimate() - root) < 1e-10)


def test_guarded_callbacks_and_order() raises:
    for limit in range(2, 22):
        var samples = ArcPointer(List[Float64]())

        def f(x: Float64) {imm samples} -> Float64:
            samples[].append(x)
            return 2 - x * x

        var root = toms748_solve(f, 0, 2, max_evaluations=limit)
        assert_equal(len(samples[]), root.evaluations)
        assert_true(root.evaluations <= limit)
        assert_equal(samples[][0], 0.0)
        assert_equal(samples[][1], 2.0)
        var a = Float64(0)
        var b = Float64(2)
        for i in range(2, len(samples[])):
            var x = samples[][i]
            assert_true(a < x < b)
            if x * x < 2:
                a = x
            else:
                b = x
        assert_equal(root.lower, a)
        assert_equal(root.upper, b)
        assert_equal(root.lower_value, 2 - a * a)
        assert_equal(root.upper_value, 2 - b * b)
        if root.status == RootStatus.budget_exhausted:
            assert_equal(root.evaluations, limit)
        else:
            assert_equal(root.status, RootStatus.converged)
            assert_true(b - a <= 1e-12 + 1e-12 * b)


def test_tiny_values_and_precision_limit() raises:
    var tiny = bitcast[DType.float64](UInt64(1))
    var lo = Float64(1)
    var hi = nextafter(lo, Float64(2))

    def step(x: Float64) {imm lo, imm tiny} -> Float64:
        return -tiny if x == lo else tiny

    var stuck = toms748_solve(step, lo, hi, absolute=tiny, relative=0)
    assert_equal(stuck.status, RootStatus.precision_exhausted)
    assert_equal(stuck.evaluations, 2)
    assert_equal(stuck.estimate(), lo)
    var endpoint = toms748_solve(
        lambda (x: Float64): x - 3, 0, 3, max_evaluations=2
    )
    assert_equal(endpoint.status, RootStatus.converged)
    assert_equal(endpoint.evaluations, 2)
    assert_equal(endpoint.lower, 3.0)
    var underflow = toms748_solve(
        lambda (x: Float64): (x - 0.125) * 1e-300, -1, 1
    )
    assert_true(abs(underflow.estimate() - 0.125) < 1e-11)
    var large = toms748_solve(lambda (x: Float64): x * 1.7e308, -1, 1)
    assert_equal(large.estimate(), 0.0)


def test_invalid_options_and_evaluations() raises:
    var calls = ArcPointer(0)

    def f(x: Float64) {imm calls} -> Float64:
        calls[] += 1
        return x

    with assert_raises(error=RootError.invalid_interval):
        _ = toms748_solve(f, -1e308, 1e308)
    with assert_raises(error=RootError.invalid_interval):
        _ = toms748_solve(f, 0, 0)
    with assert_raises(error=RootError.invalid_interval):
        _ = toms748_solve(f, nan[.float64](), 1)
    with assert_raises(error=RootError.invalid_tolerance):
        _ = toms748_solve(f, -1, 1, absolute=0, relative=0)
    with assert_raises(error=RootError.invalid_tolerance):
        _ = toms748_solve(f, -1, 1, relative=inf[.float64]())
    with assert_raises(error=RootError.invalid_budget):
        _ = toms748_solve(f, -1, 1, max_evaluations=1)
    assert_equal(calls[], 0)
    with assert_raises(error=RootError.no_sign_change):
        _ = toms748_solve(f, -1, -0.5)
    assert_equal(calls[], 2)
    with assert_raises(error=RootError.nonfinite_value):
        _ = toms748_solve(
            lambda (x: Float64): x if abs(x) == 1 else nan[.float64](), -1, 1
        )


def test_weight_lanes_and_scales() raises:
    for k in range(1, 257):
        var target = Float64(k) / 17
        for scale in [1e-200, 1.0, 1e200]:

            def curve(x: Float64) {imm target, imm scale} -> Float64:
                return (x * x - target) * scale

            var baseline = toms748_solve[1](curve, 0, 4)
            assert_true(abs(baseline.estimate() - sqrt(target)) < 1e-11)
            comptime for width in [2, 4]:
                var result = toms748_solve[width](curve, 0, 4)
                assert_equal(result.status, RootStatus.converged)
                assert_equal(result.lower, baseline.lower)
                assert_equal(result.upper, baseline.upper)
                assert_equal(result.evaluations, baseline.evaluations)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
