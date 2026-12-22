"""Enumerated draws and independent statistical reconstructions."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
