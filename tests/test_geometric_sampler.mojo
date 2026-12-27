from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, ldexp, nextafter, log1p, floor
from std.random import Random
from datastructures import GeometricSampler, DistributionError, RandomWordEngine
from draw_model import Words, verify_draws


@fieldwise_init
struct PhiloxWords(Copyable, RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = UInt64(UInt32.max)
    var gen: Random[]

    def next_word(mut self) -> UInt64:
        return UInt64(self.gen.step()[0])


def test_stdlib_stream_and_log_transform() raises:
    var wrapped = PhiloxWords(Random(seed=17))
    var direct = Random(seed=17)
    var law = GeometricSampler(0.125)
    for _ in range(4096):
        var hi = UInt64(direct.step()[0]) & ((UInt64(1) << 26) - 1)
        var lo = UInt64(direct.step()[0]) & ((UInt64(1) << 27) - 1)
        var p = Float64((hi << 27) | lo) / 9007199254740992
        assert_equal(
            law.sample(wrapped), Int(floor(log1p(-p) / log1p(Float64(-0.125))))
        )
    assert_equal(wrapped.next_word(), UInt64(direct.step()[0]))


def test_dyadic_boundaries_and_tail() raises:
    var law = GeometricSampler(0.5)
    for k in range(1, 54):
        var u = 1 - ldexp(Float64(1), -Int32(k))
        assert_equal(law.from_unit(u), k)
        assert_equal(law.from_unit(nextafter(u, Float64(0))), k - 1)
    var w = Words(0, Words.max_word, 0)
    assert_equal(law.sample(w), 0)
    assert_equal(law.sample(w), 53)
    for p in [Float64(0.25), 0.003, 0.875, 1e-10]:
        var varx = (1 - p) / (p * p)
        var cut = Int(1 / p)
        verify_draws(
            GeometricSampler(p),
            (1 - p) / p,
            varx,
            6 + 1 / varx,
            cut,
            1 - (1 - p) ** Float64(cut + 1),
        )


def test_failure_leaves_prefix() raises:
    var w = Words(0, Words.max_word, 0)
    var dest = Array[Int, 3](fill=-1)
    var least = nextafter(Float64(0), Float64(1))
    var tiny = GeometricSampler(least)
    assert_equal(tiny.from_unit(least), 1)
    var zero = Words(0, 0, 0)
    assert_equal(tiny.sample(zero), 0)
    var law = GeometricSampler(1e-300)
    with assert_raises[DistributionError]():
        law.sample_into(w, Span(dest))
    assert_equal(dest[0], 0)
    assert_equal(dest[1], -1)
    assert_equal(dest[2], -1)
    assert_equal(w.calls, 2)
    assert_equal(GeometricSampler(1).sample(w), 0)
    assert_equal(w.calls, 2)
    for p in [Float64(0), -0.1, 1.1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = GeometricSampler(p)
    for u in [Float64(-1), 1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = law.from_unit(u)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
