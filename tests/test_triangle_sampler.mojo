from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import TriangleSampler, MT19937, RandomWordEngine


struct FixedUnit(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 53) - 1
    var word: UInt64

    def __init__(out self, word: UInt64):
        self.word = word

    def next_word(mut self) -> UInt64:
        return self.word


def test_transform() raises:
    for mode in [0.0, 0.25, 0.5, 1.0]:
        var law = TriangleSampler(0, mode, 1)
        assert_equal(law.from_unit(0), 0.0)
        assert_equal(law.from_unit(1), 1.0)
        assert_equal(law.from_unit(mode), mode)
        for i in range(1, 100):
            var u = Float64(i) / 100
            var x = law.from_unit(u)
            var cdf = x * x / mode if x < mode else 1 - (1 - x) * (1 - x) / (
                1 - mode
            )
            assert_true(abs(cdf - u) < 1e-14)
        var source = FixedUnit(UInt64(1) << 52)
        assert_equal(law.sample(source), law.from_unit(0.5))


def test_invalid_and_extremes() raises:
    with assert_raises():
        _ = TriangleSampler(1, 1, 1)
    with assert_raises():
        _ = TriangleSampler(0, 2, 1)
    with assert_raises():
        _ = TriangleSampler(-1e308, 0, 1e308)
    with assert_raises():
        _ = TriangleSampler(0, nan[.float64](), 1)
    with assert_raises():
        _ = TriangleSampler(0, 0, inf[.float64]())
    var law = TriangleSampler(-1e300, 0, 1e300)
    assert_true(-1e300 <= law.from_unit(0.25) <= 0)
    with assert_raises():
        _ = law.from_unit(-0.1)
    with assert_raises():
        _ = law.from_unit(1.1)
    with assert_raises():
        _ = law.from_unit(nan[.float64]())


def test_endpoint_cancellation() raises:
    var falling = TriangleSampler(0, 0, 1e300)
    assert_true(abs(falling.from_unit(1e-300) - 0.5) < 1e-14)
    var rising = TriangleSampler(0, 1e300, 1e300)
    assert_true(abs(rising.from_unit(1e-300) / 1e150 - 1) < 1e-14)


def test_seeded_frequency() raises:
    var law = TriangleSampler(0, 0.5, 1)
    var a = MT19937(20261223)
    var b = a.copy()
    var counts = Array[Int, 4](fill=0)
    for _ in range(65536):
        var x = law.sample(a)
        assert_equal(x, law.sample(b))
        var k = min(3, Int(x * 4))
        counts[k] += 1
    var expected: Array[Int, 4] = [8192, 24576, 24576, 8192]
    for i in range(4):
        assert_true(abs(counts[i] - expected[i]) <= 650)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
