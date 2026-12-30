"""Error scaling, norm stability and width equivalence on pending steps."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import hypot, sqrt, nan, inf, isfinite
from std.memory import bitcast
from datastructures import StiffStepper, StepError
from rosenbrock_model import decay, jac, constant, zero_jac


def test_component_model_all_widths() raises:
    for n in [1, 2, 3, 7, 8, 15, 16, 17, 31, 32, 33]:
        var x = List[Float64](capacity=n + 1)
        x.append(nan[.float64]())
        for i in range(n):
            x.append(Float64(19 * i % 29 - 14) / 8)
        var a = StiffStepper(0, x[1:])
        _ = a.rosenbrock_trial(decay, jac, 0.0625)
        var ratios = a.scaled_errors(1e-8, 1e-5)
        var rms = a.rms_error(1e-8, 1e-5)
        var peak = Float64(0)
        var norm = Float64(0)
        assert_equal(len(ratios), n)
        for i in range(n):
            var scale = Float64(1e-8) + Float64(1e-5) * max(
                abs(x[i + 1]), abs(a.trial_state()[i])
            )
            var value = abs(a.estimate()[i]) / scale
            assert_equal(ratios[i], value)
            peak = max(peak, value)
            norm = hypot(norm, value)
        assert_equal(peak, a.error_ratio(1e-8, 1e-5))
        assert_true(abs(rms - norm / sqrt(Float64(n))) <= 2e-15 * peak)
        assert_true(rms <= peak)
        comptime for w in [1, 2, 4, 8, 16]:
            var b = StiffStepper[w](0, x[1:])
            _ = b.rosenbrock_trial(decay, jac, 0.0625)
            assert_equal(b.rms_error(1e-8, 1e-5), rms)
            b.accept()
            assert_equal(b.scaled_errors(1e-8, 1e-5), ratios)
            assert_equal(b.rms_error(1e-8, 1e-5), rms)
        a.discard()
        var peak_after = Float64(0)
        for r in ratios:
            peak_after = max(peak_after, r)
        assert_equal(peak_after, peak)


def test_tolerance_precedence_and_zero_scales() raises:
    var x = List[Float64](length=17, fill=0)
    var a = StiffStepper[8](0, x)
    var bad: List[Float64] = [-1, nan[.float64](), inf[.float64]()]
    for v in bad:
        with assert_raises(error=StepError.invalid_tolerance()):
            _ = a.scaled_errors(v, 1)
        with assert_raises(error=StepError.invalid_tolerance()):
            _ = a.rms_error(1, v)
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = a.rms_error(0, 0)
    with assert_raises(error=StepError.invalid_tolerance()):
        _ = a.scaled_errors(0, 1.001)
    with assert_raises(error=StepError.no_trial()):
        _ = a.rms_error(1, 1)
    _ = a.rosenbrock_trial(constant, zero_jac, 1)
    assert_equal(a.rms_error(0, 1), 0.0)
    assert_equal(a.scaled_errors(0, 1), x)
    a.discard()
    with assert_raises(error=StepError.no_trial()):
        _ = a.scaled_errors(1, 0)


def test_extreme_norms_and_denominators() raises:
    # Prescribe the sixth correction exactly, with no earlier increments.
    var x = List[Float64](length=9, fill=0)
    var tiny = bitcast[.float64](UInt64(1))
    for scale in [Float64(1e-200), Float64(1e200), Float64(1e307)]:
        var count = 0

        def spike(
            t: Float64, y: List[Float64], mut dy: List[Float64]
        ) {mut count, scale}:
            count += 1
            for i in range(len(y)):
                dy[i] = 4 * scale if count == 6 and i % 2 == 0 else 0

        var a = StiffStepper[4](0, x)
        _ = a.rosenbrock_trial(spike, zero_jac, 1)
        assert_true(
            abs(a.rms_error(1, 0) / scale - sqrt(Float64(5) / 9)) < 1e-15
        )
        if scale > 1:
            assert_equal(a.rms_error(tiny, 0), inf[.float64]())
        assert_equal(a.rms_error(0, 1), sqrt(Float64(5) / 9))
        if scale < 1:
            assert_equal(a.scaled_errors(0, tiny)[0], inf[.float64]())
            assert_equal(a.rms_error(0, tiny), inf[.float64]())
        if scale == 1e307:
            var largest = Float64(1.79e308)
            var expect = (0.5 * scale) / (0.5 * largest + 0.5 * scale)
            assert_equal(a.scaled_errors(largest, 1)[0], expect)
            assert_true(
                abs(a.rms_error(largest, 1) / expect - sqrt(Float64(5) / 9))
                < 1e-15
            )


def test_rescale_before_final_multiplication() raises:
    # Each ratio fits and so does their RMS, although their L2 norm
    # exceeds Float64.max. Reversing the scales also exercises mixed tails.
    var n = 33
    var x = List[Float64](length=n, fill=0)
    for reverse in [False, True]:
        var count = 0

        def spike(
            t: Float64, y: List[Float64], mut dy: List[Float64]
        ) {mut count, reverse}:
            count += 1
            for i in range(len(y)):
                var j = len(y) - i - 1 if reverse else i
                dy[i] = Float64(j + 1) * 4 if count == 6 else 0

        var a = StiffStepper[16](0, x)
        _ = a.rosenbrock_trial(spike, zero_jac, 1)
        var v = a.scaled_errors(2e-307, 0)
        var rms = a.rms_error(2e-307, 0)
        var expected = sqrt(Float64((n + 1) * (2 * n + 1)) / 6)
        assert_true(isfinite(rms))
        assert_true(abs((rms * Float64(2e-307)) / expected - 1) < 1e-15)
        assert_equal(v[0], Float64(n if reverse else 1) / Float64(2e-307))


def test_embedded_order() raises:
    var x: List[Float64] = [1, -1, 2]
    var a = StiffStepper(0, x)
    var last = Float64(0)
    for k in [32, 64, 128, 256]:
        _ = a.rosenbrock_trial(decay, jac, 1 / Float64(k))
        var e = a.rms_error(1, 0)
        assert_true(isfinite(e) and e > 0)
        if k > 32:
            assert_true(last / e > 14 and last / e < 18)
        last = e


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
