from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import CategoryHistogram


def test_categories() raises:
    var labels: List[Int] = [7, 4, 0, 8]
    var h = CategoryHistogram(labels)
    var b = h.copy()
    var model = Dict[Int, Int]()
    var missing = 0
    for i in range(1001):
        var x = (i * 17) % 11
        if i % 2:
            h.fill(x)
        else:
            b.fill(x)
        if x in labels:
            model[x] = model.get(x, 0) + 1
        else:
            missing += 1
    h.merge(b)
    var total = Int(h.unknown())
    assert_equal(total, missing)
    for i in range(len(labels)):
        assert_equal(h.index(labels[i]), i)
        assert_equal(Int(h[i]), model[labels[i]])
        total += Int(h[i])
    assert_equal(total, 1001)
    with assert_raises():
        h.merge(CategoryHistogram[Int]([7, 0, 4, 8]))
    with assert_raises():
        _ = CategoryHistogram[Int]([7, 7])
    with assert_raises():
        _ = h[4]
    var s = CategoryHistogram[String]([])
    s.fill("a")
    assert_equal(Int(s.unknown()), 1)
    var first = h[0]
    b.fill(99, UInt64.max - b.unknown())
    with assert_raises():
        h.merge(b)
    assert_equal(h[0], first)


def test_compact_snapshot() raises:
    var values = List[String](capacity=65537)
    values.append("alpha")
    values.append("beta")
    values.append("gamma")
    var h = CategoryHistogram(values)
    values.clear()
    assert_equal(h.index("beta"), 1)
    assert_true(h._labels.capacity() <= 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
