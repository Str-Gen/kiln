"""Detail-only hard and soft thresholding."""

from std.math import abs, inf, nan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import HaarPyramid, HaarError
from haar_model import signal, synthesis, near, energy


def test_threshold_tie() raises:
    var x: List[Float64] = [2, 0, 4, 0, 7]
    var p = HaarPyramid(x, 1)
    var cutoff = p.detail(1)[0]
    var a: List[Float64] = [1, 1, 4, 0, 7]
    var b: List[Float64] = [1, 1, 3, 1, 7]
    near(p.threshold(cutoff), a)
    near(p.threshold[True](cutoff), b)
    near(p.threshold(0), x)
    near(p.threshold[True](0), x)
    near(p.reconstruct(), x)


def test_explicit_reconstruction() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for n in [0, 1, 2, 3, 17, 32, 63, 64, 65, 257]:
            var x = signal(n)
            var p = HaarPyramid[w](x)
            var old = p.coefficients()
            comptime for soft in [False, True]:
                for cutoff in [Float64(0), Float64(1.123), Float64(1e40)]:
                    var y = List[Float64]()
                    var lost = Float64(0)
                    for i in range(n):
                        var v = old[i]
                        var z = v
                        if i >= len(p.approximation()):
                            if abs(v) <= cutoff:
                                z = 0
                            elif soft:
                                z = v - cutoff if v > 0 else v + cutoff
                        y.append(z)
                        lost += (z - v) * (z - v)
                    var size = len(p.approximation())
                    for level in range(p.levels(), 0, -1):
                        size += len(p.detail(level))
                        var a = synthesis(y[:size])
                        for i in range(size):
                            y[i] = a[i]
                    var z = p.threshold[soft](cutoff)
                    near(z, y, 3e-13)
                    var err = Float64(0)
                    for i in range(n):
                        err += (z[i] - x[i]) * (z[i] - x[i])
                    assert_true(
                        abs(lost - err) <= 2e-14 * max(Float64(1), energy(x))
                    )
            near(p.reconstruct(), x, 2e-13)


def test_invalid_and_identity() raises:
    var x = signal(13)
    var p = HaarPyramid(x, 0)
    assert_equal(p.threshold(Float64.max_finite), x)
    var empty = HaarPyramid(signal(0))
    for t in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises(error=HaarError.threshold):
            _ = empty.threshold(t)
        with assert_raises(error=HaarError.threshold):
            _ = p.threshold[True](t)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
