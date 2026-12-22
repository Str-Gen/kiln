from std.math import inf, nan, nextafter
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import WeightedHistogram, VariableHistogram, WeightTotals


def _check(got: WeightTotals, values: List[Float64]) raises:
    var total = Float64(0)
    var squares = Float64(0)
    for x in values:
        total += x
        squares += x * x
    assert_equal(got.sum_weights, total)
    assert_equal(got.sum_squares, squares)


def test_weighted_lists_and_merges() raises:
    var edges: List[Float64] = [-5.0, -0.75, 0.0, 1.0, 8.0, 12.0]
    var h = WeightedHistogram(edges)
    var a = WeightedHistogram(edges)
    var b = WeightedHistogram(edges)
    var counts = VariableHistogram(edges)
    var buckets = List[List[Float64]]()
    for _ in range(7):
        buckets.append(List[Float64]())
    var s = UInt64(1801)
    for i in range(5000):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Float64(Int((s >> 32) % 201) - 70) / 8
        var w = Float64(Int((s >> 20) % 257) - 128) / 16
        var j = 0
        while j < len(edges) and x >= edges[j]:
            j += 1
        buckets[j].append(w)
        assert_equal(h.index(x), j - 1)
        assert_equal(h.index(x), counts.index(x))
        h.fill(x, w)
        if i % 3 == 0:
            a.fill(x, w)
        else:
            b.fill(x, w)
    edges[0] = -12.0
    var frozen = b.copy()
    a.merge(b)
    assert_equal(len(h), 5)
    for i in range(len(h)):
        _check(h[i], buckets[i + 1])
        _check(a[i], buckets[i + 1])
        assert_equal(frozen[i].sum_weights, b[i].sum_weights)
    _check(a.underflow(), buckets[0])
    _check(a.overflow(), buckets[6])
    _check(h.underflow(), buckets[0])
    _check(h.overflow(), buckets[6])


def test_small_terms_and_boundary_values() raises:
    var h = WeightedHistogram([0.0, 1.0])
    var other = h.copy()
    h.fill(0, 1e16)
    h.fill(0)
    other.fill(0, -1e16)
    h.merge(other)
    assert_equal(h[0].sum_weights, 1)
    assert_true(abs(h[0].sum_squares - 2e32) <= 4e16)
    h.fill(nextafter(Float64(1), Float64(0)), -0.25)
    assert_equal(h[0].sum_weights, 0.75)
    h.fill(1.0, 0.5)
    assert_equal(h.overflow().sum_squares, 0.25)
    var snapshot = h[0]
    h.fill(0)
    assert_equal(snapshot.sum_weights, 0.75)


def test_nonfinite_and_late_merge_rejection() raises:
    var h = WeightedHistogram([0.0, 1.0, 2.0])
    var b = h.copy()
    h.fill(0, 2)
    b.fill(0, 7)
    h.fill(3, 1e154)
    b.fill(3, -1e154)
    for x in [inf[.float64](), -inf[.float64](), nan[.float64]()]:
        with assert_raises():
            h.fill(x, 1)
        with assert_raises():
            h.fill(0, x)
        with assert_raises():
            _ = h.index(x)
        with assert_raises():
            _ = WeightedHistogram([0.0, x])
    with assert_raises():
        h.fill(0, 1e200)
    with assert_raises():
        h.fill(3, -1e154)
    with assert_raises():
        h.merge(b)
    with assert_raises():
        h.merge(WeightedHistogram([0.0, 0.5, 2.0]))
    with assert_raises():
        h.merge(WeightedHistogram([0.0, 2.0]))
    for i in [-1, 2]:
        with assert_raises():
            _ = h[i]
    with assert_raises():
        _ = WeightedHistogram([0.0, 1.0, 1.0])
    with assert_raises():
        _ = WeightedHistogram([])
    assert_equal(h[0].sum_weights, 2)
    assert_equal(h[0].sum_squares, 4)
    assert_equal(h[1].sum_squares, 0)
    assert_equal(h.overflow().sum_weights, 1e154)
    assert_equal(h.overflow().sum_squares, Float64(1e154) * Float64(1e154))


def test_fractional_weights_and_edge_capacity() raises:
    var edges = List[Float64](capacity=4096)
    edges.append(0)
    edges.append(1)
    var h = WeightedHistogram(edges)
    var b = WeightedHistogram(edges)
    var counts = VariableHistogram(edges)
    assert_equal(h._edges.capacity(), 2)
    assert_equal(counts._edges.capacity(), 2)
    for i in range(10000):
        if i % 7:
            h.fill(0.25, 0.1)
        else:
            b.fill(0.25, 0.1)
    h.merge(b)
    assert_true(abs(h[0].sum_weights - 1000) <= 5e-13)
    assert_true(abs(h[0].sum_squares - 100) <= 8e-14)
    var tiny = nextafter(Float64(0), Float64(1))
    h.fill(-1, tiny)
    assert_equal(h.underflow().sum_weights, tiny)
    assert_equal(h.underflow().sum_squares, 0)
    var a = WeightedHistogram(edges)
    var r = WeightedHistogram(edges)
    r.fill(0, 1e16)
    r.fill(0, 1)
    a.fill(0, -1e16)
    a.merge(r)
    assert_equal(a[0].sum_weights, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
