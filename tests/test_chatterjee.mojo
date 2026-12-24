"""Directional dependence against direct counts and enumerated permutations."""

from std.collections import ImmSpan
from std.math import abs, inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    chatterjee_correlation,
    chatterjee_correlation_mnn,
    next_permutation,
)


def _check(x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], unique: Bool) raises:
    var n = len(x)
    var ranks = List[Int](length=n, fill=0)
    var norm = 0
    var variation = 0
    for i in range(n):
        var l = 0
        for v in y:
            ranks[i] += Int(v <= y[i])
            l += Int(v >= y[i])
        norm += l * (n - l)
        if i:
            variation += abs(ranks[i] - ranks[i - 1])
    var want = 1 - Float64(n * variation) / Float64(2 * norm)
    comptime for w in [1, 2, 4, 8]:
        assert_true(abs(chatterjee_correlation[w](x, y) - want) < 2e-14)
    if unique:
        for m in range(1, n + 1):
            if n > 70 and not (m <= 21 or m == n // 2 or m >= n - 2):
                continue
            var total = 0
            for i in range(n):
                for j in range(1, m + 1):
                    total += min(
                        ranks[i], ranks[i + j] if i + j < n else ranks[i]
                    )
            var denom = (n + 1) * (4 * n * m + m * (m + 1))
            var expected = Float64(24 * total) / Float64(denom) - 2
            comptime for w in [1, 2, 4, 8]:
                assert_true(
                    abs(chatterjee_correlation_mnn[w](x, y, m) - expected)
                    < 3e-14
                )


def test_all_distinct_permutations() raises:
    for n in range(2, 8):
        var x = List[Float64]()
        for i in range(n):
            x.append(Float64(3 * i - 7))
        var y = x.copy()
        while True:
            _check(x, y, True)
            if not next_permutation(y):
                break


def test_tied_responses() raises:
    var count = 3
    for n in range(2, 8):
        count *= 3
        var x = List[Float64]()
        for i in range(n):
            x.append(Float64(i // 2))
        for code in range(count):
            var rem = code
            var y = List[Float64]()
            var variable = False
            for i in range(n):
                y.append(Float64(rem % 3 - 1))
                variable |= y[i] != y[0]
                rem //= 3
            if variable:
                _check(x, y, False)


def test_large_windows_and_tails() raises:
    for n in [19, 32, 63, 131, 257, 513]:
        var x: List[Float64] = [0]
        var y: List[Float64] = [0]
        for i in range(n):
            x.append(Float64(i))
            y.append(Float64((5 * i + 2) % n))
        _check(x[1:], y[1:], True)


def test_implicit_stable_order() raises:
    var x: List[Float64] = [3, 1, 3, 2, 2, 0]
    var y: List[Float64] = [0, 2, 5, 4, 1, 3]
    var sx: List[Float64] = [0, 1, 2, 2, 3, 3]
    var sy: List[Float64] = [3, 2, 4, 1, 0, 5]
    var before = x.copy()
    var after = y.copy()
    assert_equal(chatterjee_correlation(x, y), chatterjee_correlation(sx, sy))
    for m in range(1, 7):
        assert_equal(
            chatterjee_correlation_mnn(x, y, m),
            chatterjee_correlation_mnn(sx, sy, m),
        )
    assert_equal(x, before)
    assert_equal(y, after)
    var ordered: List[Float64] = [1, 2, 3, 4, 5, 6]
    assert_true(
        abs(chatterjee_correlation(ordered, ordered) - Float64(4) / 7) < 1e-14
    )


def test_chatterjee_rejects() raises:
    var x: List[Float64] = [1, 2, 3]
    var y: List[Float64] = [1, 1, 1]
    with assert_raises():
        _ = chatterjee_correlation(x, y)
    with assert_raises():
        _ = chatterjee_correlation(x, x[:2])
    with assert_raises():
        _ = chatterjee_correlation(x[:1], y[:1])
    with assert_raises():
        _ = chatterjee_correlation(x[:0], y[:0])
    with assert_raises():
        _ = chatterjee_correlation_mnn(x, x, 0)
    with assert_raises():
        _ = chatterjee_correlation_mnn(x, x, 4)
    y[0] = 2
    with assert_raises():
        _ = chatterjee_correlation_mnn(x, y, 1)
    for bad in [nan[.float64](), inf[.float64]()]:
        y[1] = bad
        with assert_raises():
            _ = chatterjee_correlation(x, y)
        with assert_raises():
            _ = chatterjee_correlation_mnn(y, x, 2)


def test_word_boundaries_and_long_windows() raises:
    # A full permutation scrambled within and across words. Padding,
    # complete interior words and partial endpoints all contribute.
    var n = 4099
    var x = List[Float64]()
    var y = List[Float64]()
    var ranks = List[Int]()
    for i in range(n):
        var rank = (987 * i + 61) % n + 1
        ranks.append(rank)
        x.append(Float64(i))
        y.append(Float64(rank - 2048) / 7)
    for m in [31, 32, 63, 64, 65, 257, 1024, 1025, 2049, 4099]:
        var total = 0
        for i in range(n):
            var stop = min(n, i + m + 1)
            for k in range(i + 1, stop):
                total += min(ranks[i], ranks[k])
            total += (i + m + 1 - stop) * ranks[i]
        var expected = (
            Float64(24 * total) / Float64((n + 1) * m * (4 * n + m + 1)) - 2
        )
        comptime for w in [1, 2, 4, 8]:
            assert_true(
                abs(chatterjee_correlation_mnn[w](x, y, m) - expected) < 2e-14
            )


def test_radix_order_and_zero_ties() raises:
    # Include two signed zeros in the same class. Distinct responses
    # compare the original record order for that predictor tie.
    var n = 321
    var x = List[Float64]()
    var y = List[Float64]()
    for i in range(n):
        var v = (i * 59) % n - 160
        x.append(Float64(v) / 13)
        y.append(Float64((i * 71) % n - 160) / 21)
    x[0] = -0.0
    x[1] = 0.0
    x[2] = -Float64.max_finite
    x[3] = Float64.max_finite
    x[4] = 5e-324
    x[5] = -5e-324
    var indices = List[Int]()
    for i in range(n):
        indices.append(i)
    sort[stable=True](indices, lambda a, b {x}: x[a] < x[b])
    var sx = List[Float64]()
    var sy = List[Float64]()
    for i in indices:
        sx.append(x[i])
        sy.append(y[i])
    assert_equal(chatterjee_correlation(x, y), chatterjee_correlation(sx, sy))
    assert_equal(
        chatterjee_correlation_mnn(x, y, 75),
        chatterjee_correlation_mnn(sx, sy, 75),
    )
    sy[0] = -0.0
    sy[5] = 0.0
    _check(sx, sy, False)
    with assert_raises():
        _ = chatterjee_correlation_mnn[8](sx, sy, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
