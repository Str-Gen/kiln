"""Exact packing order, prefix lengths and independent reconstruction."""

from std.math import abs, inf
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import HaarPyramid, HaarError
from haar_model import signal, analysis, near, energy


def test_levels_and_round_trips() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for n in [0, 1, 2, 3, 7, 8, 15, 16, 19, 32, 63, 64, 65, 257]:
            var a = signal(n)
            var length = n
            var level = 0
            var expected = a.copy()
            while True:
                var p = HaarPyramid[w](a, level)
                assert_equal(len(p), n)
                assert_equal(p.levels(), level)
                near(p.coefficients(), expected, 2e-13)
                near(p.approximation(), expected[:length], 2e-13)
                near(p.reconstruct(), a, 2e-13)
                assert_true(
                    abs(energy(p.coefficients()) - energy(a))
                    <= 1e-14 * energy(a)
                )
                if length <= 1:
                    var full = HaarPyramid[w](a)
                    assert_equal(full.levels(), level)
                    assert_equal(full.reconstruct(), p.reconstruct())
                    break
                var b = analysis(expected[:length])
                for i in range(length):
                    expected[i] = b[i]
                length -= length // 2
                level += 1
                var t = HaarPyramid[w](a, level)
                near(t.detail(level), b[length:], 2e-13)


def test_owned_snapshot() raises:
    var a = signal(139)
    var p = HaarPyramid[8](a[1:138])
    var saved = p.copy()
    var rec = p.reconstruct()
    a[1] += 100
    rec[0] += 100
    near(p.reconstruct(), signal(139)[1:138], 2e-13)
    near(saved.reconstruct(), p.reconstruct())
    for i in range(1, p.levels() + 1):
        near(p.detail(i), saved.detail(i))


def test_level_errors() raises:
    var a = signal(5)
    for k in [-2, 4, 5, Int.max]:
        with assert_raises(error=HaarError.level):
            _ = HaarPyramid(a, k)
    var x = HaarPyramid(a, 2)
    for k in [-1, 0, 3, 4, Int.max]:
        with assert_raises(error=HaarError.level):
            _ = x.detail(k)
    a[1] = inf[.float64]()
    with assert_raises(error=HaarError.nonfinite):
        _ = HaarPyramid(a, 0)
    var huge = List[Float64](length=4, fill=0.625 * Float64.max_finite)
    _ = HaarPyramid(huge, 1)
    with assert_raises(error=HaarError.overflow):
        _ = HaarPyramid(huge)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
