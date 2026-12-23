from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import VariableHistogram
from std.math import inf, nan, nextafter
from std.collections import Counter


def test_edges() raises:
    var infinity = inf[.float64]()
    var edges: List[Float64] = [
        -5.0,
        -0.5,
        0.0,
        1.0,
        nextafter(Float64(1), infinity),
        1024.0,
    ]
    var h = VariableHistogram(edges)
    var c = Counter[Int]()
    var total = 0
    for edge in edges:
        for x in [
            nextafter(edge, -infinity),
            edge,
            nextafter(edge, infinity),
            infinity,
            -infinity,
            nan[.float64](),
        ]:
            var j = -1
            for y in edges:
                if x < y:
                    break
                j += 1
            assert_equal(h.index(x), j)
            c[j] += 1
            total += 1
            h.fill(x)
    edges.clear()
    var count = h.underflow() + h.overflow()
    assert_equal(h.underflow(), UInt64(c[-1]))
    assert_equal(h.overflow(), UInt64(c[len(h)]))
    for i in range(len(h)):
        assert_equal(h[i], UInt64(c[i]))
        count += h[i]
    assert_equal(count, UInt64(total))
    with assert_raises():
        _ = h[-1]
    with assert_raises():
        h.fill(1, UInt64.max)
    with assert_raises():
        _ = VariableHistogram([])
    with assert_raises():
        _ = VariableHistogram([1.0])
    for x in [Float64(0), Float64(-1), infinity, nan[.float64]()]:
        with assert_raises():
            _ = VariableHistogram([0.0, x])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
