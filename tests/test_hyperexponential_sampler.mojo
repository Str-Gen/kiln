"""Exact phase comparisons, conditional waiting times and mixture survival."""

from std.math import exp, inf, isfinite, log, nan, nextafter
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BigRational,
    DistributionError as Failure,
    ExponentialDistribution,
    HyperexponentialDistribution,
    HyperexponentialSampler,
    MT19937,
)
from continuous_model import near
from real_draw_model import midpoint
from draw_model import Words, frequency


def test_phase_ties_and_ownership() raises:
    var w: List[Float64] = [-1, 0, 1, 0, 3, -0.0]
    var r: List[Float64] = [-1, 4, 0.5, 1, 3, 7]
    var s = HyperexponentialSampler(w[1:], r[1:])
    w.clear()
    r.clear()
    var c = s.copy()
    assert_equal(s.phase(-0.0), 1)
    assert_equal(c.phase(nextafter(Float64(0.25), 0)), 1)
    assert_equal(c.phase(0.25), 3)
    assert_equal(s.phase(nextafter(Float64(1), 0)), 3)
    assert_equal(s.from_units(0.25, 0), 0)
    near(c.from_units(0, 0.5), 2 * log(Float64(2)))
    near(c.from_units(0.25, 0.5), log(Float64(2)) / 3)


def test_precise_cut_selection() raises:
    var w: List[Float64] = [1, 2]
    var r: List[Float64] = [1, 2, 3]
    var s = HyperexponentialSampler(w, r[:2])
    var third = Float64(1) / 3
    # The binary64 immediately below the rational cut still belongs to zero.
    assert_equal(s.phase(third), 0)
    assert_equal(s.phase(nextafter(third, 1)), 1)
    var tiny = bitcast[.float64](UInt64(1))
    var big = Float64.max_finite
    w = [big, tiny, big]
    var middle = HyperexponentialSampler(w, r)
    assert_equal(middle.phase(nextafter(Float64(0.5), 0)), 0)
    assert_equal(middle.phase(0.5), 1)
    assert_equal(middle.phase(nextafter(Float64(0.5), 1)), 2)
    w = [tiny, big, tiny]
    var narrow = HyperexponentialSampler(w, r)
    assert_equal(narrow.phase(0), 0)
    assert_equal(narrow.phase(tiny), 1)
    assert_equal(narrow.phase(nextafter(Float64(1), 0)), 1)
    w = [tiny, tiny, tiny]
    var small = HyperexponentialSampler(w, r)
    assert_equal(small.phase(third), 0)
    assert_equal(small.phase(nextafter(third, 1)), 1)


def test_integer_grid_and_rescaling() raises:
    for scale in [bitcast[.float64](UInt64(1)), Float64(1), Float64(1 << 42)]:
        for n in range(1, 25):
            var w = List[Float64]()
            var r = List[Float64](length=n, fill=1)
            var prefix = List[Int]()
            var total = 0
            for i in range(n):
                var weight = (i * 37 + 3) % 11
                total += weight
                w.append(Float64(weight) * scale)
                prefix.append(total)
            var s = HyperexponentialSampler(w, r)
            for x in range(256):
                var k = 0
                while prefix[k] * 256 <= total * x:
                    k += 1
                assert_equal(s.phase(Float64(x) / 256), k)


def test_exact_rational_oracle() raises:
    var weights: List[Float64] = []
    var rates: List[Float64] = []
    var sums = List[BigRational]()
    var total = BigRational.from_float64(0)
    for i in range(49):
        var w = Float64((i * 137) % 19) / Float64(2 + i % 7)
        if i % 13 == 2:
            w *= 1e-270
        weights.append(w)
        rates.append(Float64(1 + i))
        total = total + BigRational.from_float64(w)
        sums.append(total.copy())
    var s = HyperexponentialSampler(weights, rates)
    for part in sums:
        var cut = (part / total).to_float64()
        for u in [cut, nextafter(cut, 0), nextafter(cut, 1)]:
            if u >= 1:
                continue
            var target = BigRational.from_float64(u) * total
            var i = 0
            while sums[i] <= target:
                i += 1
            assert_equal(s.phase(u), i)


def test_survival_and_stream_order() raises:
    var w: List[Float64] = [1, 0, 3]
    var r: List[Float64] = [0.5, 1, 3]
    var s = HyperexponentialSampler(w, r)
    var d = HyperexponentialDistribution(w, r)
    var slow = ExponentialDistribution(0.5)
    var fast = ExponentialDistribution(3)
    var a = MT19937(20261230)
    var b = a.copy()
    var replay = a.copy()
    var counts = Array[Int, 5](fill=0)
    var cuts: List[Float64] = [0.01, 0.125, 0.5, 1, 4]
    var first = 0
    comptime n = 32768
    for _ in range(n):
        var k, t = s.sample_with_phase(a)
        assert_equal(t, s.sample(b))
        var u = midpoint(replay)
        var v = midpoint(replay)
        assert_equal(k, 0 if u < 0.25 else 2)
        assert_equal(t, s.from_units(u, v))
        if k == 0:
            first += 1
            near(t, slow.quantile(v))
        else:
            near(t, fast.quantile(v))
        for j in range(5):
            counts[j] += Int(t > cuts[j])
    var word = replay.next_word()
    assert_equal(a.next_word(), word)
    assert_equal(b.next_word(), word)
    frequency(first, n, 0.25)
    for j in range(5):
        var x = cuts[j]
        var p = 0.25 * exp(-0.5 * x) + 0.75 * exp(-3 * x)
        near(d.survival(x), p)
        frequency(counts[j], n, p)
    var buffer = Array[Float64, 17](fill=-1)
    s.sample_into(a, Span(buffer)[1:16])
    for j in range(1, 16):
        assert_equal(buffer[j], s.sample(b))
    assert_equal(buffer[0], -1)
    assert_equal(buffer[16], -1)


def test_single_phase_and_exponent_range() raises:
    var tiny = bitcast[.float64](UInt64(1))
    var w: List[Float64] = [0, 1]
    var r: List[Float64] = [1, tiny]
    var s = HyperexponentialSampler(w, r)
    assert_equal(s.from_units(0, tiny), 1)
    var words = Words(0, Words.max_word, 0)
    with assert_raises(error=Failure.result_too_large):
        _ = s.sample(words)
    assert_equal(words.calls, 2)
    r[1] = Float64.max_finite
    var rapid = HyperexponentialSampler(w, r)
    var x = rapid.sample(words)
    assert_true(x > 0 and isfinite(x))
    assert_equal(words.calls, 4)
    assert_equal(rapid.from_units(0.5, tiny), 0)


def test_domain() raises:
    var w: List[Float64] = [0, 1]
    var r: List[Float64] = [1, 1]
    var s = HyperexponentialSampler(w, r)
    with assert_raises(error=Failure.invalid_weights):
        _ = HyperexponentialSampler(w[:0], r[:0])
    with assert_raises(error=Failure.invalid_weights):
        _ = HyperexponentialSampler(w, r[:1])
    with assert_raises(error=Failure.invalid_weights):
        _ = HyperexponentialSampler(w[:1], r[:1])
    for bad in [
        Float64(-1),
        nan[.float64](),
        inf[.float64](),
        -inf[.float64](),
    ]:
        w[0] = bad
        with assert_raises(error=Failure.invalid_weights):
            _ = HyperexponentialSampler(w, r)
        w[0] = 0
        r[0] = bad
        with assert_raises(error=Failure.invalid_rate):
            _ = HyperexponentialSampler(w, r)
        r[0] = 1
    r[0] = 0
    with assert_raises(error=Failure.invalid_rate):
        _ = HyperexponentialSampler(w, r)
    for bad in [Float64(-1), 1, inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = s.phase(bad)
        with assert_raises(error=Failure.invalid_probability):
            _ = s.from_units(0, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
