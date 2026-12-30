from std.testing import TestSuite, assert_true, assert_raises
from std.math import abs, inf, nan
from datastructures import BinomialObservation, DistributionError


def test_binomial_coverage() raises:
    for n in range(1, 17):
        for level in [0.5, 0.8, 0.95, 0.99]:
            var captured = List[Float64](length=65, fill=0)
            var choose = 1
            for k in range(n + 1):
                var lo, hi = BinomialObservation(n, k).confidence_interval(
                    level
                )
                for i in range(65):
                    var p = Float64(i) / 64
                    if lo <= p + 1e-14 and hi >= p - 1e-14:
                        var mass = Float64(choose)
                        for _ in range(k):
                            mass *= p
                        for _ in range(n - k):
                            mass *= 1 - p
                        captured[i] += mass
                choose = choose * (n - k) // (k + 1)
            for total in captured:
                assert_true(total + 1e-14 >= level)


def test_reflection_nesting_and_endpoints() raises:
    for n in [0, 1, 2, 7, 32, 1000, 1000000]:
        for k in [0, n // 3, n // 2, n]:
            var obs = BinomialObservation(n, k)
            var left = Float64(1)
            var right = Float64(0)
            for c in [0.0, 0.5, 0.9, 0.95, 0.9999999999999999, 1.0]:
                var lo, hi = obs.confidence_interval(c)
                var a, b = BinomialObservation(n, n - k).confidence_interval(c)
                assert_true(0 <= lo <= hi <= 1)
                assert_true(lo <= left and hi >= right)
                assert_true(abs(lo + b - 1) < 2e-13 and abs(hi + a - 1) < 2e-13)
                if c == 1 or not n:
                    assert_true(lo == 0 and hi == 1)
                left = lo
                right = hi


def test_default_and_invalid_level() raises:
    var obs = BinomialObservation(10, 3)
    var lo, hi = obs.confidence_interval()
    assert_true(abs(lo - 0.06673951117773447) < 1e-14)
    assert_true(abs(hi - 0.6524528500599972) < 1e-14)
    for c in [-0.01, 1.001, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = BinomialObservation(0, 0).confidence_interval(c)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
