from std.collections import ImmSpan
from std.math import inf, nextafter
from std.testing import TestSuite, assert_equal
from datastructures import (
    RealInterval,
    IntervalRelation,
    interval_horner,
    interval_horner_many,
)

comptime I = RealInterval
comptime R = IntervalRelation


def test_relations() raises:
    for a in range(-3, 4):
        for b in range(a, 4):
            var x = I(Float64(a), Float64(b))
            for c in range(-3, 4):
                for d in range(c, 4):
                    var y = I(Float64(c), Float64(d))
                    var yes = [True, True, True, True, True, True]
                    var maybe = [False, False, False, False, False, False]
                    for j in range(a, b + 1):
                        for k in range(c, d + 1):
                            var z = [
                                j < k,
                                j <= k,
                                j == k,
                                j != k,
                                j >= k,
                                j > k,
                            ]
                            for i in range(6):
                                yes[i] &= z[i]
                                maybe[i] |= z[i]
                    var pos = 0
                    comptime for r in [R.lt, R.le, R.eq, R.ne, R.ge, R.gt]:
                        assert_equal(x.certainly[r](y), yes[pos])
                        assert_equal(x.possibly[r](y), maybe[pos])
                        assert_equal(
                            x.certainly[r](I()) or I().possibly[r](x), False
                        )
                        pos += 1


def test_enclosure() raises:
    var a = [I(2), I(-1), I(0), I(3)]
    var empty = List[I]()
    assert_equal(interval_horner(empty, I(5)) == I(0), True)
    assert_equal(interval_horner(empty, I()).is_empty(), True)
    assert_equal(interval_horner(a, I(2)) == I(24), True)
    for low in range(-5, 6):
        for high in range(low, 6):
            var r = interval_horner(a, I(Float64(low), Float64(high)))
            for j in range(2 * low, 2 * high + 1):
                var x = Float64(j) * 0.5
                assert_equal(r.contains(2 - x + 3 * x * x * x), True)
    a[1] = I()
    assert_equal(interval_horner(a, I(4)).is_empty(), True)


def test_widths_and_ownership() raises:
    var x: List[I] = [I(0)]
    var big = inf[.float64]()
    var u = nextafter(Float64(0), Float64(1))
    for j in range(-11, 12):
        var v = Float64(j) * 0.1
        x.append(I(v, v + 0.35))
    x.extend(
        [
            I(),
            I.whole(),
            I(-big, -1),
            I(1, big),
            I(Float64.max_finite),
            I(u),
            I(-u),
            I(0),
        ]
    )
    var cases: List[List[I]] = [
        List[I](),
        [I(1)],
        [I(2), I(-2, 3), I(0.1), I(3.2)],
        [I(0), I(-0.25)],
        [I(), I(3)],
        [I(0), I.whole()],
    ]
    for c in cases:
        for n in range(len(x)):
            var xs = ImmSpan(x)[1 : n + 1]
            comptime for w in [1, 2, 4, 8]:
                var batch = interval_horner_many[w](c, xs)
                assert_equal(len(batch), n)
                for i in range(n):
                    assert_equal(batch[i] == interval_horner(c, xs[i]), True)
    var coeffs: List[I] = [I(1), I(2)]
    var result = interval_horner_many(coeffs, x)
    x[0] = I(5)
    coeffs.clear()
    assert_equal(result[0] == I(1), True)


def test_vector_groups_and_tied_extrema() raises:
    var points = List[I](capacity=260)
    points.append(I())
    for i in range(-128, 131):
        var x = Float64(i) / 31
        points.append(I(min(x, -x) - 0.25, max(x, -x)))
    var u = nextafter(Float64(0), Float64(1))
    var coeffs: List[I] = [I(0.1, 0.2), I(-1, 1), I(0.125), I(-1.3, 1.3)]
    var shifted = ImmSpan(points)[1:]
    for _ in range(6):
        var scalar = interval_horner_many[1](coeffs, shifted)
        comptime for w in [2, 4, 8]:
            var result = interval_horner_many[w](coeffs, shifted)
            for i in range(len(shifted)):
                assert_equal(result[i] == scalar[i], True)
        coeffs.append(I(0.25, 1.25))
    points[2] = I(u)
    points[8] = I(Float64.max_finite)
    points[15] = I(-inf[.float64](), 0)
    var scale = [I(0), I(0.25, 2)]
    var batch = interval_horner_many[8](scale, points)
    for i in range(len(points)):
        assert_equal(batch[i] == interval_horner(scale, points[i]), True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
