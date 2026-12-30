"""Endpoint and gap witnesses for every surviving connected component."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import ContinuousInterval, IntervalBounds
from continuous_interval_model import cases, samples, Endpoint


def test_all_differences() raises:
    var all = cases()
    for a in all:
        for b in all:
            var expected = a[1] & ~b[1]
            var pieces = a[0].difference(b[0])
            assert_equal(pieces.capacity(), 2)
            var seen = 0
            var n = 0
            var previous = False
            for tick in range(17):
                var inside = (expected & (1 << tick)) != 0
                n += Int(inside and not previous)
                previous = inside
            assert_equal(len(pieces), n)
            for x in pieces:
                assert_true(x and a[0].covers(x))
                assert_true(not b[0].overlaps(x))
                var bits = samples(x)
                assert_true(bits != 0 and (seen & bits) == 0)
                assert_true(bits > seen)
                seen |= bits
            assert_equal(seen, expected)
            if n == 2:
                assert_true(pieces[0].upper() <= pieces[1].lower())


def test_singleton_residues() raises:
    var x = ContinuousInterval(Int.min, Int.max, IntervalBounds.closed)
    var y = ContinuousInterval(Int.min, Int.max, IntervalBounds.open)
    var remaining = x.difference(y)
    assert_equal(len(remaining), 2)
    assert_true(remaining[0].is_singleton() and Int.min in remaining[0])
    assert_true(remaining[1].is_singleton() and Int.max in remaining[1])
    assert_equal(len(y.difference(x)), 0)


def test_copies_only_for_output() raises:
    var n = ArcPointer(0)
    var x = ContinuousInterval(Endpoint(0, n), Endpoint(10, n))
    for k in range(13):
        var y = ContinuousInterval(Endpoint(k, n), Endpoint(k + 1, n))
        n[] = 0
        var fragments = x.difference(y)
        assert_equal(n[], 2 * len(fragments))
        for piece in fragments:
            assert_true(x.covers(piece))
    var s = ContinuousInterval(String("a"), String("z"))
    var middle = ContinuousInterval(String("bb"), String("cc"))
    var parts = s.difference(middle)
    s = middle^
    assert_equal(s.lower(), "bb")
    assert_equal(parts[0].lower(), "a")
    assert_equal(parts[1].upper(), "z")
    assert_true(String("bb") not in parts[0])
    assert_true(String("cc") in parts[1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
