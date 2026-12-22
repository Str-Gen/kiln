"""Enumerated draws and independent statistical reconstructions."""

from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    leave_one_out,
    StatisticsError,
    bootstrap_interval,
    AliasSampler,
    Reservoir,
    ResampleError,
)


def test_reservoir_exact_trees() raises:
    for n in range(8):
        for k in range(n + 1):
            var leaves = 1
            if k:
                for i in range(k + 1, n + 1):
                    leaves *= i
            var counts = List[Int](length=1 << n, fill=0)
            for leaf in range(leaves):
                var seed = leaf
                var next = k + 1
                var valid = True

                def draw(bound: Int) {mut seed, mut next, mut valid} -> Int:
                    valid = valid and bound == next
                    next += 1
                    var j = seed % bound
                    seed //= bound
                    return j

                var r = Reservoir[Int](k)
                for i in range(n):
                    r.push(i, draw)
                assert_equal(r.seen(), n)
                assert_equal(len(r), k)
                var sample = r.take()
                assert_equal(next, n + 1 if k else 1)
                assert_true(valid)
                var mask = 0
                for item in sample:
                    assert_true(
                        item >= 0 and item < n and (mask & (1 << item)) == 0
                    )
                    mask |= 1 << item
                counts[mask] += 1
            var expected = counts[(1 << k) - 1]
            assert_true(expected > 0)
            for subset in range(1 << n):
                var bits = 0
                for j in range(n):
                    bits += (subset >> j) & 1
                assert_equal(counts[subset], expected if bits == k else 0)


def test_reservoir_failure_reuse() raises:
    with assert_raises(error=ResampleError.invalid_size()):
        _ = Reservoir[Int](-1)
    var r = Reservoir[String](2)
    var text = String("first")
    r.push(text, lambda n: 0)
    text = String("second")
    with assert_raises(error=ResampleError.too_short()):
        _ = r.take()
    r.push(text, lambda n: 0)
    with assert_raises(error=ResampleError.bad_draw(2)):
        r.push("third", lambda n: n)
    with assert_raises(error=ResampleError.bad_draw(2)):
        r.push("third", lambda n: -1)
    assert_equal(r.seen(), 2)
    r.push("third", lambda n: 1)
    var sample = r.take()
    assert_equal(sample[0], "first")
    assert_equal(sample[1], "third")
    assert_equal(r.seen(), 0)
    r.push("new", lambda n: 0)
    r.reset()
    assert_equal(len(r), 0)
    assert_equal(sample[1], "third")


def _mass(weights: List[Int]) raises:
    var sampler = AliasSampler(weights)
    var counts = List[Int](length=len(weights), fill=0)
    var total = 0
    for value in weights:
        total += value
    assert_equal(sampler.total(), total)
    for i in range(len(sampler)):
        var cell = sampler.cell(i)
        assert_true(0 <= cell.cut and cell.cut <= total)
        assert_true(0 <= cell.alias and cell.alias < len(weights))
        for t in range(total):
            var j = sampler.draw(i, t)
            assert_equal(j, i if t < cell.cut else cell.alias)
            counts[j] += 1
    for i in range(len(weights)):
        assert_equal(counts[i], len(weights) * weights[i])


def test_alias_exact_mass() raises:
    var count = 1
    for n in range(1, 7):
        count *= 4
        for word in range(1, count):
            var weights = List[Int]()
            var v = word
            for _ in range(n):
                weights.append(v % 4)
                v //= 4
            _mass(weights)
    var extreme: List[Int] = [0, Int.max - 1, 1]
    var table = AliasSampler(extreme)
    extreme.clear()
    assert_equal(table.total(), Int.max)
    assert_equal(table.draw(0, 0), 1)
    assert_equal(table.draw(2, 2), 2)
    assert_equal(table.draw(2, 3), 1)
    assert_equal(table.draw(1, Int.max - 1), 1)


def test_alias_rejections() raises:
    var weights = List[Int]()
    with assert_raises(error=ResampleError.invalid_total()):
        _ = AliasSampler(weights)
    weights.extend([0, 0])
    with assert_raises(error=ResampleError.invalid_total()):
        _ = AliasSampler(weights)
    weights[1] = -1
    with assert_raises(error=ResampleError.negative_weight(1)):
        _ = AliasSampler(weights)
    weights[0] = 1
    weights[1] = Int.max
    with assert_raises(error=ResampleError.invalid_total()):
        _ = AliasSampler(weights)
    weights[1] = 0
    var w = AliasSampler(weights)
    with assert_raises(error=ResampleError.invalid_column()):
        _ = w.draw(2, 0)
    with assert_raises(error=ResampleError.invalid_column()):
        _ = w.cell(-1)
    with assert_raises(error=ResampleError.invalid_ticket()):
        _ = w.draw(0, 1)
    with assert_raises(error=ResampleError.invalid_ticket()):
        _ = w.draw(1, -1)


def _sum(values: List[Float64]) -> Float64:
    var s = Float64(0)
    for x in values:
        s += x
    return s


def test_bootstrap_complete_small_experiments() raises:
    for n in range(1, 6):
        var x = List[Float64]()
        var b = 1
        for i in range(n):
            x.append(Float64(2 * i - 3))
            b *= n
        var draws = List[Int]()
        var sums = List[Int]()
        for row in range(b):
            var word = row
            var value = 0
            for _ in range(n):
                value += 2 * (word % n) - 3
                draws.append(word % n)
                word //= n
            sums.append(value)
        sort(sums)
        for q in range(5):
            var rank = q * (b - 1)
            var lo = rank // 4
            var hi = (rank + 3) // 4
            var ref_value = (
                Float64(sums[lo] * (4 - rank % 4) + sums[hi] * (rank % 4)) / 4
            )
            var p = Float64(q) / 4
            var ci = bootstrap_interval(x, draws, _sum, p, 1)
            assert_equal(ci, (ref_value, Float64(sums[b - 1])))
            assert_equal(ci, bootstrap_interval(x, draws, _sum, p, 1))
        draws.reverse()
        assert_equal(
            bootstrap_interval(x, draws, _sum, 0, 1),
            (Float64(sums[0]), Float64(sums[b - 1])),
        )


def test_bootstrap_checks_before_callbacks() raises:
    var x: List[Float64] = [-1.7e308, 1.7e308]
    var draws: List[Int] = [0, 0, 1, 1]
    var calls = 0

    def first(a: List[Float64]) {mut calls} -> Float64:
        calls += 1
        return a[0]

    assert_equal(
        bootstrap_interval(x, draws, first, 0.5, 0.5), (Float64(0), Float64(0))
    )
    assert_equal(calls, 2)
    draws[3] = 2
    with assert_raises(error=ResampleError.bad_draw(3)):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    draws[3] = -1
    with assert_raises(error=ResampleError.bad_draw(3)):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    draws[3] = 0
    with assert_raises(error=ResampleError.nonfinite_statistic(0)):
        _ = bootstrap_interval(x, draws, _sum, 0, 1)
    for p in [nan[.float64](), inf[.float64](), Float64(-0.2), Float64(0.9)]:
        with assert_raises(error=ResampleError.invalid_probability()):
            _ = bootstrap_interval(x, draws, first, p, 0.5)
    x[1] = nan[.float64]()
    with assert_raises(error=ResampleError.nonfinite_observation(1)):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    _ = draws.pop()
    with assert_raises(error=ResampleError.invalid_size()):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    draws.clear()
    with assert_raises(error=ResampleError.invalid_size()):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    x.clear()
    with assert_raises(error=ResampleError.invalid_size()):
        _ = bootstrap_interval(x, draws, first, 0, 1)
    assert_equal(calls, 2)


def test_leave_one_out_rebuild() raises:
    for n in [2, 3, 7, 32, 63, 257, 1025]:
        for shift in [Float64(0), Float64(1 << 44)]:
            for scale in [0, 1]:
                var x = List[Float64]()
                for i in range(n):
                    x.append(shift + Float64(scale * ((71 * i) % 23 - 7)))
                var estimates = leave_one_out(x)
                assert_equal(len(estimates), n)
                for k in range(n):
                    var s = 0
                    var ss = 0
                    var d = n - 1
                    for j in range(n):
                        if j != k:
                            var v = Int(x[j] - shift)
                            s += v
                            ss += v * v
                    var expected = Float64(ss * d - s * s) / Float64(d * d)
                    var mean = shift + Float64(s) / Float64(d)
                    assert_true(
                        abs(estimates[k].mean - mean)
                        <= max(Float64(1e-13), shift * 2.3e-16)
                    )
                    assert_true(abs(estimates[k].variance - expected) < 1e-12)


def test_leave_one_out_rejections_and_outliers() raises:
    var x = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = leave_one_out(x)
    x.append(1.7e308)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = leave_one_out(x)
    x.append(-1.7e308)
    var y = leave_one_out(x)
    assert_equal(y[0].mean, x[1])
    assert_equal(y[1].mean, x[0])
    assert_equal(y[1].variance, Float64(0))
    x.append(2)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        _ = leave_one_out(x)
    x[0] = 1
    x[1] = nan[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        _ = leave_one_out(x)
    x[1] = 1e100
    var e = leave_one_out(x)
    x.clear()
    assert_equal(e[1].mean, Float64(1.5))
    assert_equal(e[1].variance, Float64(0.25))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
