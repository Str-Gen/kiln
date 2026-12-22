from std.math import inf, nan, nextafter
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import ProfileHistogram, ProfileBin


def _check(bin: ProfileBin, xs: List[Float64], base: Float64) raises:
    assert_equal(bin.count(), len(xs))
    if not len(xs):
        assert_false(bin.mean())
        assert_false(bin.population_variance())
        assert_false(bin.sample_variance())
        return
    var offset = Float64(0)
    for x in xs:
        offset += x - base
    offset /= Float64(len(xs))
    var sum = Float64(0)
    for x in xs:
        var diff = (x - base) - offset
        sum += diff * diff
    var want = base + offset
    var ulp = nextafter(want, inf[.float64]()) - want
    assert_true(abs(bin.mean().value() - want) <= max(Float64(1e-13), 2 * ulp))
    var pop = sum / Float64(len(xs))
    assert_true(
        abs(bin.population_variance().value() - pop)
        <= 2e-12 * max(Float64(1), pop)
    )
    if len(xs) == 1:
        assert_false(bin.sample_variance())
    else:
        var sample = sum / Float64(len(xs) - 1)
        assert_true(
            abs(bin.sample_variance().value() - sample)
            <= 2e-12 * max(Float64(1), sample)
        )


def test_two_pass_centered_reference() raises:
    for base in [Float64(0), Float64(1e12), Float64(-1e15)]:
        var edges: List[Float64] = [-5.0, 0.0, 0.5, 2.0, 8.0, 19.0]
        var h = ProfileHistogram(edges)
        var a = h.copy()
        var b = h.copy()
        var c = h.copy()
        var buckets = List[List[Float64]]()
        for _ in range(7):
            buckets.append(List[Float64]())
        var s = UInt64(1901)
        for i in range(6000):
            s = s * 6364136223846793005 + 1442695040888963407
            var x = Float64(Int((s >> 32) % 241) - 80) / 8
            var v = base + Float64(Int((s >> 16) % 65) - 32) / 8
            var j = 0
            while j < len(edges) and x >= edges[j]:
                j += 1
            buckets[j].append(v)
            assert_equal(h.index(x), j - 1)
            h.fill(x, v)
            if i % 7 < 3:
                a.fill(x, v)
            elif i % 7 == 3:
                b.fill(x, v)
            else:
                c.fill(x, v)
        var right = b.copy()
        right.merge(c)
        var alt = a.copy()
        alt.merge(right)
        a.merge(b)
        a.merge(c)
        for i in range(len(h)):
            _check(h[i], buckets[i + 1], base)
            _check(a[i], buckets[i + 1], base)
            _check(alt[i], buckets[i + 1], base)
        _check(a.underflow(), buckets[0], base)
        _check(a.overflow(), buckets[6], base)


def test_empty_singleton_and_roundoff() raises:
    _check(ProfileBin(), [], 0)
    var h = ProfileHistogram([0.0, 1.0, 2.0])
    _check(h[1], [], 0)
    h.fill(0, 1e16)
    var snap = h[0]
    h.fill(0, Float64(1e16) + 2)
    _check(snap, [Float64(1e16)], 1e16)
    assert_equal(h[0].sample_variance().value(), 2.0)
    assert_equal(h[0].population_variance().value(), 1.0)
    h.fill(2, 1e308)
    h.fill(2, 1e308)
    assert_equal(h.overflow().mean().value(), 1e308)
    assert_equal(h.overflow().sample_variance().value(), 0)
    h.fill(-1, -8e153)
    h.fill(-1, 8e153)
    assert_true(
        abs(h.underflow().sample_variance().value() / 1.28e308 - 1) < 1e-14
    )
    for x in [Float64(1e16), Float64(1), Float64(-1e16)]:
        h.fill(1, x)
    assert_true(abs(h[1].mean().value() - Float64(1) / 3) < 1e-14)


def test_empty_merge_and_failure_atomicity() raises:
    var h = ProfileHistogram([0.0, 1.0])
    var other = h.copy()
    h.fill(0, 1)
    h.merge(other)
    other.merge(h)
    h.fill(2, 1e154)
    other.fill(2, -1e154)
    with assert_raises():
        h.merge(other)
    with assert_raises():
        h.fill(2, -1e154)
    with assert_raises():
        h.merge(ProfileHistogram([0.0, 2.0]))
    with assert_raises():
        _ = ProfileHistogram([2.0, 1.0])
    for v in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises():
            h.fill(v, 1)
        with assert_raises():
            h.fill(0, v)
    for j in [-1, 1]:
        with assert_raises():
            _ = h[j]
    assert_equal(h[0].count(), 1)
    assert_equal(h.overflow().count(), 1)
    assert_equal(h.overflow().mean().value(), 1e154)
    var big = ProfileHistogram([0.0, 1.0])
    big.fill(0, 2)
    for _ in range(53):
        var same = big.copy()
        big.merge(same)
    assert_equal(big[0].count(), 1 << 53)
    with assert_raises():
        big.fill(0, 2)
    with assert_raises():
        big.merge(h)
    assert_equal(big[0].count(), 1 << 53)
    assert_equal(big[0].sample_variance().value(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
