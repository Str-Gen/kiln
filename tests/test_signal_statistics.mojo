"""Oracle power ratios and peak-to-RMS against direct bounded energy sums."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import abs, inf, isfinite, ldexp, log10, nan, sqrt
from datastructures import SignalToNoise, crest_factor, oracle_snr


def _near(x: Float64, y: Float64) raises:
    assert_true(isfinite(x))
    assert_true(abs(x - y) <= 3e-13 * (1 + abs(y)), String(x, " vs ", y))


def test_reference_and_tails() raises:
    var s: List[Float64] = [-1]
    var a: List[Float64] = [-1]
    var peak = Float64(0)
    var noise = Float64(0)
    var energy = Float64(0)
    var total = Float64(0)
    for i in range(129):
        var x = Float64((17 * i + 2) % 61 - 30) / 8
        var d = Float64((7 * i + 11) % 31 - 15) / 16
        s.append(x)
        a.append(x + d)
        total += x
        energy += x * x
        noise += d * d
        peak = max(peak, abs(x))
        var n = Float64(i + 1)
        var raw = energy / noise
        var shifted = (energy - total * total / n) / noise
        comptime for w in [1, 2, 4, 8]:
            var r = oracle_snr[w](s[1:], a[1:])
            _near(r.ratio, raw)
            _near(r.decibels, 10 * log10(raw))
            _near(crest_factor[w](s[1:]), peak / sqrt(energy / n))
            if i:
                var c = oracle_snr[w, True](s[1:], a[1:])
                _near(c.ratio, shifted)
                _near(c.decibels, 10 * log10(shifted))


def test_zero_power_and_alias() raises:
    var s: List[Float64] = [1, -1, 1, -1]
    var z: List[Float64] = [0, -0.0, 0, 0]
    var c: List[Float64] = [7, 7, 7, 7]
    assert_equal(crest_factor(s), 1)
    assert_equal(crest_factor(c), 1)
    var perfect = oracle_snr[4](s, s)
    assert_equal(perfect.ratio, inf[.float64]())
    assert_equal(perfect.decibels, inf[.float64]())
    var quiet = oracle_snr(z, s)
    assert_equal(quiet.ratio, 0)
    assert_equal(quiet.decibels, -inf[.float64]())
    assert_equal(oracle_snr[4, True](c, z).ratio, 0)
    with assert_raises():
        _ = oracle_snr(z, z)
    with assert_raises():
        _ = oracle_snr[4, True](c, c)
    with assert_raises():
        _ = crest_factor(z)


def test_full_range() raises:
    var hi = Float64.max_finite
    var small = Float64(5e-324)
    var s: List[Float64] = [hi, -hi, 0, 0]
    var a: List[Float64] = [-hi, hi, 0, 0]
    var tiny: List[Float64] = [small, -small, 0, 0]
    var almost: List[Float64] = [hi, -hi, small, 0]
    var expected = 10 * (
        log10(Float64(2)) + 2 * (log10(hi) - (-1074 * log10(Float64(2))))
    )
    comptime for w in [1, 2, 4, 8]:
        _near(crest_factor[w](s), sqrt(Float64(2)))
        _near(crest_factor[w](tiny), sqrt(Float64(2)))
        _near(oracle_snr[w](s, a).ratio, 0.25)
        var exact = oracle_snr[w, True](s, almost)
        assert_equal(exact.ratio, inf[.float64]())
        _near(exact.decibels, expected)
        var low = oracle_snr[w](tiny, s)
        assert_equal(low.ratio, 0)
        _near(low.decibels, 20 * ((-1074 * log10(Float64(2))) - log10(hi)))


def test_centered_signal() raises:
    var offset = Float64(1 << 50)
    var clean = List[Float64]()
    var received = List[Float64]()
    for i in range(37):
        var v = offset + Float64(i - 18)
        clean.append(v)
        received.append(v + 0.5)
    var before = clean.copy()
    var after = received.copy()
    _near(oracle_snr[8, True](clean, received).ratio, 456)
    assert_equal(clean, before)
    assert_equal(received, after)


def test_subnormal_ratio() raises:
    var x = List[Float64](length=17, fill=ldexp(Float64(1), Int32(-537)))
    var y = List[Float64](length=17, fill=1)
    comptime for w in [1, 2, 4, 8]:
        var snr = oracle_snr[w](x, y)
        assert_equal(snr.ratio, Float64(5e-324))
        _near(snr.decibels, -10740 * log10(Float64(2)))


def test_rejections() raises:
    var x: List[Float64] = [1, 2, 3]
    var y: List[Float64] = [1, 2, 3]
    with assert_raises():
        _ = crest_factor(x[:0])
    with assert_raises():
        _ = oracle_snr(x[:0], y[:0])
    with assert_raises():
        _ = oracle_snr(x, y[:1])
    for v in [inf[.float64](), nan[.float64]()]:
        y[2] = v
        with assert_raises():
            _ = oracle_snr(x, y)
        with assert_raises():
            _ = oracle_snr[2, True](y, x)
        with assert_raises():
            _ = crest_factor[2](y)


def test_displaced_anchor_and_blocks() raises:
    # Centering the entire series at the outlier makes a difference
    # of moments poorly conditioned. The scaled pass must retain it.
    for n in [127, 128, 129, 257, 1025, 8193]:
        var signal = List[Float64](length=n, fill=8)
        signal[0] = 1
        var received = List[Float64](length=n, fill=7)
        received[0] = 0
        var size = Float64(n)
        var expected = 49 * (size - 1) / (size * size)
        comptime for w in [1, 2, 4, 8]:
            var r = oracle_snr[w, True](signal, received)
            _near(r.ratio, expected)
            _near(r.decibels, 10 * log10(expected))
            _near(crest_factor[w](signal), 8 / sqrt((64 * size - 63) / size))
    var z = List[Float64](length=129, fill=1)
    z[64] = nan[.float64]()
    with assert_raises():
        _ = oracle_snr[8](z, z)
    with assert_raises():
        _ = crest_factor[8](z)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
