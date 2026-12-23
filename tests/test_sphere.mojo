"""Uniform sphere directions, source advancement and SIMD equivalence."""

from std.math import cos, isfinite, sin, sqrt, tau
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import MT19937, RandomWordEngine, sample_unit_sphere


struct _Script(RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 53) - 1
    var first: UInt64
    var second: UInt64
    var count: Int

    def __init__(out self, first: UInt64, second: UInt64):
        self.first = first
        self.second = second
        self.count = 0

    def next_word(mut self) -> UInt64:
        self.count += 1
        return self.first if self.count % 2 else self.second


def test_low_dimensions() raises:
    var s = _Script(0, 1)
    assert_equal(sample_unit_sphere[1](s)[0], 1.0)
    assert_equal(sample_unit_sphere[1](s)[0], -1.0)
    var circle = sample_unit_sphere[2](s)
    assert_equal(circle[0], 1.0)
    assert_equal(circle[1], 0.0)
    assert_equal(s.count, 3)

    var equator = _Script(UInt64(1) << 52, 0)
    var p = sample_unit_sphere[3](equator)
    assert_equal(p[0], 1.0)
    assert_equal(p[1], 0.0)
    assert_equal(p[2], 0.0)
    assert_equal(equator.count, 2)
    var pole = _Script(0, 0)
    p = sample_unit_sphere[3](pole)
    assert_equal(p[0], 0.0)
    assert_equal(p[1], 0.0)
    assert_equal(p[2], -1.0)


def test_radial_endpoints_and_odd_tail() raises:
    # Each pair has the same radius and angle zero. The last sine is unused.
    for word in [UInt64(0), (UInt64(1) << 52) - 1]:
        var script = _Script(word, 0)
        var point = sample_unit_sphere[5, 2](script)
        assert_equal(script.count, 6)
        for k in range(5):
            var expected = 1 / sqrt(Float64(3)) if k % 2 == 0 else Float64(0)
            assert_true(abs(point[k] - expected) < 1e-14)


def test_quadrants_and_reduction_boundaries() raises:
    # Each pair has identical radius and angle. Normalization therefore
    # leaves half the elementary cosine and sine of the input turn.
    for i in range(9):
        for delta in range(-1, 2):
            var word = (i << 50) + delta
            if word < 0 or word >= 1 << 53:
                continue
            var script = _Script(UInt64(1) << 51, UInt64(word))
            var p = sample_unit_sphere[8, 4](script)
            var angle = (Float64(word) / 9007199254740992) * tau
            for j in range(4):
                assert_true(abs(2 * p[2 * j] - cos(angle)) <= 1.5e-15)
                assert_true(abs(2 * p[2 * j + 1] - sin(angle)) <= 1.5e-15)
            assert_equal(script.count, 8)


def _equivalent[d: Int, width: Int]() raises:
    var scalar = MT19937(17)
    var vector = scalar.copy()
    for _ in range(128):
        var a = sample_unit_sphere[d, 1](scalar)
        var b = sample_unit_sphere[d, width](vector)
        var norm = Float64(0)
        for i in range(d):
            assert_true(isfinite(b[i]) and abs(a[i] - b[i]) < 1e-14)
            norm += b[i] * b[i]
        assert_true(abs(norm - 1) < 1e-14)
    assert_equal(scalar.next_word(), vector.next_word())


def test_widths_and_tails() raises:
    comptime width = simd_width_of[Float64]()
    _equivalent[4, 8]()
    _equivalent[7, 2]()
    _equivalent[8, 4]()
    _equivalent[9, 4]()
    _equivalent[16, 8]()
    _equivalent[19, 8]()
    _equivalent[17, width]()
    _equivalent[65, width]()


def _panel[d: Int]() raises:
    var engine = MT19937(20261223)
    var sums = Array[Float64, d](fill=0)
    var squares = Array[Float64, d](fill=0)
    var positive = Array[Int, d](fill=0)
    var cross = Float64(0)
    for _ in range(32768):
        var p = sample_unit_sphere[d](engine)
        var norm = Float64(0)
        for k in range(d):
            norm += p[k] * p[k]
            sums[k] += p[k]
            squares[k] += p[k] * p[k]
            positive[k] += Int(p[k] > 0)
        assert_true(abs(norm - 1) < 1e-14)
        comptime if d > 1:
            cross += p[0] * p[1]
    for k in range(d):
        assert_true(abs(sums[k] / 32768) < 0.02)
        assert_true(abs(squares[k] / 32768 - 1.0 / Float64(d)) < 0.02)
        assert_true(abs(Float64(positive[k]) / 32768 - 0.5) < 0.02)
    assert_true(abs(cross / 32768) < 0.02)


def test_moments() raises:
    _panel[1]()
    _panel[2]()
    _panel[3]()
    _panel[8]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
