"""Exact observation reductions, engine consumption and independent uncertainty."""

from std.math import abs, inf, isfinite, nan, nextafter, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    MT19937,
    QuadratureError as Failure,
    RandomWordEngine,
    monte_carlo_box,
)
from real_draw_model import midpoint
from draw_model import Words
from continuous_model import near


@fieldwise_init
struct Scripted(RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 52) - 1
    var calls: Int

    def next_word(mut self) -> UInt64:
        self.calls += 1
        return UInt64((self.calls * 3) % 8) << 49


def test_replayed_scaled_box() raises:
    var points = List[Array[Float64, 2]]()
    var engine = Scripted(0)
    var lo: Array[Float64, 2] = [-2, 1]
    var hi: Array[Float64, 2] = [2, 3]

    def height(p: Array[Float64, 2]) {mut points} -> Float64:
        points.append(p.copy())
        return p[0] + 2 * p[1]

    var est = monte_carlo_box(height, lo, hi, engine, samples=5)
    assert_equal(engine.calls, 10)
    assert_equal(est.evaluations, 5)
    assert_equal(len(points), 5)
    var ys = List[Float64]()
    var total = Float64(0)
    for i in range(5):
        for j in range(2):
            var word = ((2 * i + j + 1) * 3) % 8
            var u = Float64(word) / 8 + Float64(1) / 9007199254740992
            assert_equal(points[i][j], lo[j] + (hi[j] - lo[j]) * u)
        var y = points[i][0] + 2 * points[i][1]
        total += y
        ys.append(y)
    var ss = Float64(0)
    for y in ys:
        ss += (y - total / 5) ** 2
    near(est.value, 8 * total / 5, rel=1e-14)
    near(est.standard_error, 8 * sqrt(ss / 20), rel=1e-14)


def test_seeds_and_dimensions() raises:
    comptime for d in [1, 2, 3, 7]:
        var lo = Array[Float64, d](fill=0)
        var hi = Array[Float64, d](fill=1)

        def linear(p: Array[Float64, d]) -> Float64:
            var y = Float64(0)
            for x in p:
                y += x
            return y

        for seed in [UInt32(11), 23, 37, 20261230]:
            var a = MT19937(seed)
            var b = a.copy()
            comptime n = 8192
            var r = monte_carlo_box(linear, lo, hi, a, samples=n)
            var expected = Float64(d) / 2
            var se = sqrt(Float64(d) / (12 * n))
            assert_true(abs(r.value - expected) <= 7 * se)
            assert_true(abs(r.standard_error - se) <= 0.05 * se)
            var sum = Float64(0)
            for _ in range(n * d):
                sum += midpoint(b)
            near(r.value, sum / n, rel=1e-13)
            assert_equal(a.next_word(), b.next_word())


def test_large_location_and_range() raises:
    var lo: Array[Float64, 1] = [0]
    var hi: Array[Float64, 1] = [1]
    var words = Words(0, Words.max_word, 0)
    var big = Float64.max_finite
    var prev = nextafter(big, 0)

    def close(p: Array[Float64, 1]) {big, prev} -> Float64:
        return big if p[0] < 0.5 else prev

    var r = monte_carlo_box(close, lo, hi, words, samples=2)
    assert_equal(r.value, prev)
    assert_equal(r.standard_error, (big - prev) * 0.5)

    def opposite(p: Array[Float64, 1]) {big} -> Float64:
        return big if p[0] < 0.5 else -big

    var s = monte_carlo_box(opposite, lo, hi, words, samples=2)
    assert_equal(s.value, 0)
    assert_equal(s.standard_error, big)

    def constant(p: Array[Float64, 1]) {big} -> Float64:
        return big

    var t = monte_carlo_box(constant, lo, hi, words, samples=3)
    assert_equal(t.value, big)
    assert_equal(t.standard_error, 0)
    hi[0] = 2
    with assert_raises(error=Failure.arithmetic_failure):
        _ = monte_carlo_box(constant, lo, hi, words, samples=3)
    assert_equal(words.calls, 10)


def test_standard_error_halfway() raises:
    # For two observations the standard error is |a-b|/2. Here the
    # exact result is halfway and must round to the lower, even neighbor.
    var lo: Array[Float64, 1] = [0]
    var hi: Array[Float64, 1] = [1]
    var words = Words(0, Words.max_word, 0)
    var a = bitcast[.float64](UInt64(0x3FF21CE09DB2575F))
    var b = bitcast[.float64](UInt64(0xBFF39FA63763FE02))

    def signal(p: Array[Float64, 1]) {a, b} -> Float64:
        return a if p[0] < 0.5 else b

    var r = monte_carlo_box(signal, lo, hi, words, samples=2)
    assert_equal(bitcast[.uint64](r.standard_error), UInt64(0x3FF2DE436A8B2AB0))


def test_negative_sign_and_subnormal_half_ties() raises:
    var lo: Array[Float64, 1] = [0]
    var hi: Array[Float64, 1] = [1]
    var words = Words(0, Words.max_word, 0)
    for k in range(32):
        var height = -bitcast[.float64](UInt64(2 * k + 1))

        def signal(p: Array[Float64, 1]) {height} -> Float64:
            return height if p[0] < 0.5 else 0

        var r = monte_carlo_box(signal, lo, hi, words, samples=2)
        var nearest = UInt64(k + k % 2)
        assert_equal(bitcast[.uint64](r.value), nearest | (UInt64(1) << 63))
        assert_equal(bitcast[.uint64](r.standard_error), nearest)
    hi[0] = Float64.max_finite

    def opposite(p: Array[Float64, 1]) -> Float64:
        return -2 if p[0] < 1e308 else 2

    with assert_raises(error=Failure.arithmetic_failure):
        _ = monte_carlo_box(opposite, lo, hi, words, samples=2)
    assert_equal(words.calls, 66)


def test_volume_and_coordinate_extremes() raises:
    var big = Float64.max_finite
    var tiny = bitcast[.float64](UInt64(1))
    var lo: Array[Float64, 3] = [-big, 0, 0]
    var hi: Array[Float64, 3] = [big, 2, 0.25]
    var words = Words(0, Words.max_word, 0)
    var valid = True

    def quarter(p: Array[Float64, 3]) {mut valid, big} -> Float64:
        valid = valid and isfinite(p[0]) and abs(p[0]) <= big
        return 0.25

    var r = monte_carlo_box(quarter, lo, hi, words, samples=5)
    assert_true(valid)
    assert_equal(r.value, big / 4)
    assert_equal(r.standard_error, 0)
    lo = [0, 0, 0]
    hi = [tiny, 0.5, 1]

    def two(p: Array[Float64, 3]) -> Float64:
        return 2

    var z = monte_carlo_box(two, lo, hi, words, samples=2)
    assert_equal(z.value, tiny)
    hi = [1e250, 1e250, 1e-250]
    near(monte_carlo_box(two, lo, hi, words, samples=2).value, 2e250, rel=2e-15)


def test_degenerate_validation_and_failure_order() raises:
    var lo: Array[Float64, 2] = [0, 0]
    var hi: Array[Float64, 2] = [0, 1]
    var words = Scripted(0)
    var calls = 0

    def bad(p: Array[Float64, 2]) {mut calls} -> Float64:
        calls += 1
        return nan[.float64]() if calls == 3 else 1

    var z = monte_carlo_box(bad, lo, hi, words, samples=11)
    assert_equal(z.value, 0)
    assert_equal(z.standard_error, 0)
    assert_equal(z.evaluations, 0)
    for count in [-1, 0, 1]:
        with assert_raises(error=Failure.invalid_budget):
            _ = monte_carlo_box(bad, lo, hi, words, samples=count)
    hi[1] = -1
    with assert_raises(error=Failure.invalid_scale):
        _ = monte_carlo_box(bad, lo, hi, words, samples=3)
    for value in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        hi[1] = value
        with assert_raises(error=Failure.nonfinite_input):
            _ = monte_carlo_box(bad, lo, hi, words, samples=3)
    assert_equal(calls, 0)
    assert_equal(words.calls, 0)
    hi = [1, 1]
    with assert_raises(error=Failure.nonfinite_evaluation):
        _ = monte_carlo_box(bad, lo, hi, words, samples=5)
    assert_equal(calls, 3)
    assert_equal(words.calls, 6)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
