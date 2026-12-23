"""Direct signal models independent of chunk size and internal storage."""

from std.math import inf, ldexp, nan, sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    RationalResampler,
    short_time_features,
    ZeroEnergy,
    normalized_cross_correlation,
    FIRFilter,
    SignalError,
)


def _samples(n: Int, v: Int) -> List[Float64]:
    var x = List[Float64]()
    for i in range(n):
        x.append(Float64((17 * i + 5 * v) % 19 - 9) / 8)
    return x^


def _convolve(x: List[Float64], h: List[Float64]) -> List[Float64]:
    # Scatter each input to all future positions up to the requested length.
    var y = List[Float64](length=len(x), fill=0)
    for i in range(len(x)):
        for j in range(len(h)):
            if i + j < len(y):
                y[i + j] += x[i] * h[j]
    return y^


def _part(data: List[Float64], start: Int, count: Int) -> List[Float64]:
    var out_values = List[Float64]()
    for i in range(count):
        out_values.append(data[start + i])
    return out_values^


def test_fir_every_split() raises:
    for m in range(10):
        var taps = _samples(m, 1)
        var depth = max(m - 1, 0)
        var initial = _samples(depth, 2)
        for n in range(21):
            var x = _samples(n, 3)
            var padded = initial.copy()
            padded.extend(Span(x))
            var y = _convolve(padded, taps)
            var expected = _part(y, depth, n)
            for split in range(n + 1):
                var f = FIRFilter(taps, initial)
                assert_equal(len(f), m)
                var actual = f.feed(x[:split])
                assert_equal(actual, _part(expected, 0, split))
                assert_equal(f.history(), _part(padded, split, depth))
                assert_equal(len(f.feed(x[:0])), 0)
                var other = f.copy()
                actual.extend(f.feed(x[split:]))
                assert_equal(actual, expected)
                assert_equal(f.history(), _part(padded, n, depth))
                for i in range(split, n):
                    var single = other.feed(x[i : i + 1])
                    assert_equal(single[0], expected[i])
                assert_equal(f.history(), other.history())
                f.reset(initial)
                assert_equal(f.feed(x), expected)
            assert_equal(x, _samples(n, 3))
        assert_equal(taps, _samples(m, 1))
        assert_equal(initial, _samples(depth, 2))


def test_fir_impulse_and_copied_inputs() raises:
    var x: List[Float64] = [1, 0, 0, 0, 0]
    var h: List[Float64] = [1, -2, 3, 7, -4]
    var initial = List[Float64](length=4, fill=0)
    var f = FIRFilter(h, initial)
    var expected = h.copy()
    h.clear()
    initial.clear()
    assert_equal(f.feed(x), expected)
    var h1: List[Float64] = [-1]
    var one = FIRFilter(h1, initial)
    assert_equal(one.feed(x)[0], Float64(-1))
    var empty = FIRFilter(h, initial)
    assert_equal(empty.feed(x), List[Float64](length=5, fill=0))
    assert_equal(len(empty.history()), 0)


def test_fir_rejections_are_atomic() raises:
    var h: List[Float64] = [2, 1, -1]
    var history: List[Float64] = [3, 4]
    var data: List[Float64] = [1, 2, 1e308]
    with assert_raises(error=SignalError.invalid_history()):
        _ = FIRFilter(h, history[:1])
    with assert_raises(error=SignalError.invalid_history()):
        _ = FIRFilter(h[:0], history)
    var f = FIRFilter(h, history)
    with assert_raises(error=SignalError.arithmetic_failure()):
        _ = f.feed(data)
    assert_equal(f.history(), history)
    for bad in [inf[.float64](), nan[.float64]()]:
        data[2] = bad
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = f.feed(data)
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = f.reset(data[1:])
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = FIRFilter(data, history)
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = FIRFilter(h, data[1:])
        assert_equal(f.history(), history)
    with assert_raises(error=SignalError.invalid_history()):
        _ = f.reset(data[:1])
    assert_equal(f.history(), history)
    var valid = f.feed(data[:2])
    assert_equal(valid[0], Float64(3))
    assert_equal(valid[1], Float64(1))


def test_correlation_every_lag() raises:
    for n in range(34):
        var x = _samples(n, 4)
        for m in range(1, 13):
            var h = _samples(m, 1)
            for centered in [False, True]:
                var result = normalized_cross_correlation(
                    x, h, centered=centered
                )
                assert_equal(len(result), max(0, n - m + 1))
                for i in range(len(result)):
                    # The bounded dyadic sums are exact before division.
                    var a = Float64(0)
                    var b = Float64(0)
                    var aa = Float64(0)
                    var bb = Float64(0)
                    var ab = Float64(0)
                    for j in range(m):
                        var v = x[i + j]
                        var w = h[j]
                        a += v
                        b += w
                        aa += v * v
                        bb += w * w
                        ab += v * w
                    if centered:
                        aa = Float64(m) * aa - a * a
                        bb = Float64(m) * bb - b * b
                        ab = Float64(m) * ab - a * b
                    var expected = Float64(0)
                    if aa and bb:
                        expected = ab / sqrt(aa * bb)
                    assert_true(abs(result[i] - expected) < 1e-13)
                    assert_true(abs(result[i]) <= 1)
        assert_equal(x, _samples(n, 4))


def test_correlation_zero_windows_and_impulses() raises:
    var pulse: List[Float64] = [1, 0, 0]
    var x: List[Float64] = [0, 0, -1, 0, 0, 0, 0]
    var y: List[Float64] = [0, 0, -1, 0, 0]
    assert_equal(normalized_cross_correlation(x, pulse), y)
    with assert_raises(error=SignalError.zero_energy(3)):
        _ = normalized_cross_correlation(
            x, pulse, zero_energy=ZeroEnergy.reject
        )
    var flat: List[Float64] = [7, 7, 7]
    assert_true(abs(normalized_cross_correlation(flat, flat)[0] - 1) < 1e-14)
    assert_equal(
        normalized_cross_correlation(flat, flat, centered=True)[0], Float64(0)
    )
    with assert_raises(error=SignalError.zero_energy(0)):
        _ = normalized_cross_correlation(
            x, flat, centered=True, zero_energy=ZeroEnergy.reject
        )
    var zeros = List[Float64](length=3, fill=0)
    with assert_raises(error=SignalError.zero_energy(0)):
        _ = normalized_cross_correlation(
            x, zeros, zero_energy=ZeroEnergy.reject
        )
    assert_equal(
        len(
            normalized_cross_correlation(
                x[:0], zeros, zero_energy=ZeroEnergy.reject
            )
        ),
        0,
    )
    with assert_raises(error=SignalError.empty_template()):
        _ = normalized_cross_correlation(x, pulse[:0])
    x[6] = nan[.float64]()
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = normalized_cross_correlation(x, pulse)
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = normalized_cross_correlation(pulse, x)


def test_correlation_scaled_inputs() raises:
    for scale in [Float64(1e-310), Float64(1e307)]:
        var x: List[Float64] = [scale, 2 * scale, -4 * scale, 3 * scale]
        var h: List[Float64] = [-1, -2, 4, -3]
        for centered in [False, True]:
            var y = normalized_cross_correlation(x, h, centered=centered)
            assert_true(abs(y[0] + 1) < 1e-13)
    # Centering very close numbers must retain the small representable gaps.
    var offset = Float64(9007199254740992)
    var shifted: List[Float64] = [offset, offset + 2, offset + 4, offset + 6]
    var ramp: List[Float64] = [0, 1, 2, 3]
    assert_true(
        abs(normalized_cross_correlation(shifted, ramp, centered=True)[0] - 1)
        < 1e-13
    )
    # Subtracting these finite samples before scaling would overflow.
    var extremes: List[Float64] = [1.7e308, -1.7e308, 1.7e308]
    var opposite: List[Float64] = [-1, 1, -1]
    var inverted = normalized_cross_correlation(
        extremes, opposite, centered=True
    )
    assert_true(abs(inverted[0] + 1) < 1e-14)
    var shifted_again: List[Float64] = [0, 1e-310, 2e-310, 3e-310]
    var small = normalized_cross_correlation(
        shifted_again, ramp, centered=True, zero_energy=ZeroEnergy.reject
    )
    assert_true(abs(small[0] - 1) < 1e-13)


def test_frame_exhaustive_sign_sequences() raises:
    for code in range(729):
        var x = List[Float64]()
        var digits = code
        for _ in range(6):
            x.append(Float64(digits % 3 - 1))
            digits //= 3
        for width in [1, 2, 4, 6, 7]:
            for hop in [1, 3, 7]:
                for clip in [False, True]:
                    var frames = short_time_features(
                        x, width, hop, include_partial=clip
                    )
                    var k = 0
                    for first in range(0, len(x), hop):
                        var stop = min(len(x), first + width)
                        if stop - first < width and not clip:
                            break
                        assert_true(k < len(frames))
                        var frame = frames[k]
                        assert_equal(frame.start, first)
                        assert_equal(frame.length, stop - first)
                        var energy = Float64(0)
                        var crossings = 0
                        for i in range(first, stop):
                            energy += x[i] * x[i]
                            if x[i]:
                                var j = i - 1
                                while j >= first and x[j] == 0:
                                    j -= 1
                                if j >= first and x[i] * x[j] < 0:
                                    crossings += 1
                        assert_equal(frame.energy, energy)
                        assert_equal(frame.zero_crossings, crossings)
                        assert_equal(
                            frame.zero_crossing_rate,
                            Float64(crossings)
                            / Float64(max(stop - first - 1, 1)),
                        )
                        k += 1
                    assert_equal(len(frames), k)


def test_frame_plateaus_and_numeric_limits() raises:
    var x: List[Float64] = [1, -0.0, 0, -1, 0, 1, -1, 1]
    var frames = short_time_features(x, Int.max, Int.max)
    assert_equal(len(frames), 1)
    assert_equal(frames[0].energy, Float64(5))
    assert_equal(frames[0].zero_crossings, 4)
    assert_equal(frames[0].zero_crossing_rate, Float64(4) / 7)
    assert_equal(len(short_time_features(x[:0], 3, 1)), 0)
    assert_equal(len(short_time_features(x, 3, Int.max)), 1)
    assert_equal(
        len(short_time_features(x, Int.max, 3, include_partial=False)), 0
    )
    for size in [-1, 0]:
        with assert_raises(error=SignalError.invalid_frame()):
            _ = short_time_features(x, size, 1)
        with assert_raises(error=SignalError.invalid_frame()):
            _ = short_time_features(x, 2, size)
    # Each separate square rounds to zero. Together they round to one subnormal.
    var tiny = ldexp(Float64(1), -538)
    var small = List[Float64](length=4, fill=tiny)
    assert_equal(
        short_time_features(small, 4, 4)[0].energy, bitcast[.float64](UInt64(1))
    )
    x[7] = 1e300
    with assert_raises(error=SignalError.arithmetic_failure()):
        _ = short_time_features(x, 2, 2)
    x[7] = inf[.float64]()
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = short_time_features(x, 1, 16)


def _bank(h: List[Float64], up: Int) -> List[List[Float64]]:
    var phases = List[List[Float64]]()
    for p in range(up):
        var taps = List[Float64]()
        for i in range(p, len(h), up):
            taps.append(h[i])
        phases.append(taps^)
    return phases^


def _explicit_rate(
    x: List[Float64], h: List[Float64], up: Int, down: Int, depth: Int
) -> List[Float64]:
    var expanded = List[Float64](length=up * len(x), fill=0)
    for i in range(len(x)):
        expanded[i * up] = x[i]
    var filtered = _convolve(expanded, h)
    var result = List[Float64]()
    for j in range(depth * up, len(filtered), down):
        result.append(filtered[j])
    return result^


def test_polyphase_every_split_and_impulses() raises:
    for up in range(1, 6):
        for down in range(1, 8):
            for m in [0, 1, 3, 7, 13, 16]:
                var h = _samples(m, 1)
                var bank = _bank(h, up)
                var depth = max(0, (m + up - 1) // up - 1)
                for n in range(9):
                    var x = _samples(n, 4)
                    var before = _samples(depth, 2)
                    if n % 2 == 1:
                        x = List[Float64](length=n, fill=0)
                        x[n // 2] = 1
                        before = List[Float64](length=depth, fill=0)
                    var padded = before.copy()
                    padded.extend(Span(x))
                    var expected = _explicit_rate(padded, h, up, down, depth)
                    for split in range(n + 1):
                        var f = RationalResampler(bank, down, before)
                        var out_values = f.feed(x[:split])
                        assert_equal(
                            len(out_values), (split * up + down - 1) // down
                        )
                        assert_equal(
                            f.until_next(), (down - (split * up) % down) % down
                        )
                        assert_equal(f.history(), _part(padded, split, depth))
                        var copy = f.copy()
                        assert_equal(len(f.feed(x[:0])), 0)
                        out_values.extend(f.feed(x[split:]))
                        assert_equal(out_values, expected)
                        assert_equal(f.history(), _part(padded, n, depth))
                        var suffix = List[Float64]()
                        for i in range(split, n):
                            suffix.extend(copy.feed(x[i : i + 1]))
                        assert_equal(
                            suffix,
                            _part(
                                expected,
                                len(expected) - len(suffix),
                                len(suffix),
                            ),
                        )
                        assert_equal(copy.until_next(), f.until_next())
                        f.reset(before)
                        assert_equal(f.until_next(), 0)
                        assert_equal(f.feed(x), expected)


def test_polyphase_owns_ragged_rows_and_checks_phase() raises:
    var bank: List[List[Float64]] = [[2, 1], [], [-1]]
    var before: List[Float64] = [4]
    var x: List[Float64] = [3, 1, 5]
    var f = RationalResampler(bank, 1, before)
    var sparse = RationalResampler(bank, Int.max, before)
    bank[0][0] = 42
    bank.clear()
    before[0] = 0
    var expected: List[Float64] = [10, 0, -3, 5, 0, -1, 11, 0, -5]
    assert_equal(f.feed(x), expected)
    var only = sparse.feed(x)
    assert_equal(len(only), 1)
    assert_equal(only[0], Float64(10))
    assert_equal(sparse.until_next(), Int.max - 9)
    assert_equal(len(sparse.feed(x)), 0)
    assert_equal(sparse.until_next(), Int.max - 18)
    assert_equal(sparse.history()[0], Float64(5))


def test_polyphase_atomic_errors() raises:
    var bank: List[List[Float64]] = [[2, 1], [3]]
    var before: List[Float64] = [1]
    var x: List[Float64] = [1, 2, 1e308]
    with assert_raises(error=SignalError.invalid_rate()):
        _ = RationalResampler(bank[:0], 1, before)
    for d in [0, -1]:
        with assert_raises(error=SignalError.invalid_rate()):
            _ = RationalResampler(bank, d, before)
    with assert_raises(error=SignalError.invalid_history()):
        _ = RationalResampler(bank, 1, before[:0])
    var f = RationalResampler(bank, 3, before)
    _ = f.feed(x[:1])
    assert_equal(f.until_next(), 1)
    with assert_raises(error=SignalError.arithmetic_failure()):
        _ = f.feed(x)
    assert_equal(f.until_next(), 1)
    assert_equal(f.history(), before)
    x[2] = nan[.float64]()
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = f.feed(x)
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = f.reset(x[2:])
    assert_equal(f.until_next(), 1)
    assert_equal(f.history(), before)
    bank[0][0] = inf[.float64]()
    with assert_raises(error=SignalError.nonfinite_input()):
        _ = RationalResampler(bank, 3, before)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
