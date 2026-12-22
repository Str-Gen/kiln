"""Enumerated draws and independent statistical reconstructions."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
