from std.testing import TestSuite, assert_equal
from std.math import nan, inf
from datastructures import RealInterval

comptime I = RealInterval


def test_invalid_and_unbounded() raises:
    var big = inf[.float64]()
    var bad = nan[.float64]()
    var all = I.whole()
    for part in [
        I(),
        I(3, 1),
        I(bad),
        I(bad, 2),
        I(1, bad),
        I(big),
        I(-big),
        I(big, big),
        I(-big, -big),
    ]:
        assert_equal(part.is_empty(), True)
        assert_equal(part.lower(), big)
        assert_equal(part.upper(), -big)
        assert_equal(part.is_subset(all), True)
        assert_equal(all.is_subset(part), False)
        assert_equal(part.is_subset(I()), True)
        assert_equal(part.overlaps(all), False)
        assert_equal(part.hull(all) == all, True)
        assert_equal(part.intersection(all) == I(), True)
        assert_equal(part.contains(0), False)
    assert_equal(
        all.contains(big) or all.contains(-big) or all.contains(bad), False
    )
    assert_equal(all.contains(Float64.max_finite), True)
    assert_equal(I(-0.0, 0.0) == I(0), True)
    assert_equal(I(-big, -1).hull(I(2, big)) == all, True)


def test_sets() raises:
    for a in range(-4, 5):
        for b in range(a, 5):
            var x = I(Float64(a), Float64(b))
            for c in range(-4, 5):
                for d in range(c, 5):
                    var y = I(Float64(c), Float64(d))
                    var some = False
                    var subset = True
                    for j in range(-10, 11):
                        var v = Float64(j) * 0.5
                        var l = 2 * a <= j and j <= 2 * b
                        var r = 2 * c <= j and j <= 2 * d
                        some |= l and r
                        subset &= not l or r
                        assert_equal(x.contains(v), l)
                        assert_equal(x.intersection(y).contains(v), l and r)
                        assert_equal(
                            x.hull(y).contains(v),
                            2 * min(a, c) <= j and j <= 2 * max(b, d),
                        )
                    assert_equal(x.is_subset(y), subset)
                    assert_equal(x.overlaps(y), some)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
