from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import IntRect, rectangle_intersections


def _check(g: List[IntRect]) raises:
    var r = rectangle_intersections(g)
    var count = 0
    var peak = 0
    for i in range(len(g)):
        ref a = g[i]
        var live = 0
        for b in g:
            if b.left <= a.left and a.left <= b.right:
                live += 1
        peak = max(peak, live)
        for j in range(i + 1, len(g)):
            ref b = g[j]
            if max(a.left, b.left) <= min(a.right, b.right) and max(
                a.bottom, b.bottom
            ) <= min(a.top, b.top):
                assert_true(count < len(r.pairs))
                assert_equal(r.pairs[count][0], i)
                assert_equal(r.pairs[count][1], j)
                count += 1
    assert_equal(count, len(r.pairs))
    assert_equal(peak, r.peak_active)
    # A query expands one boundary path and the hits, each with two children.
    var levels = 1
    while 1 << (levels - 1) < len(g):
        levels += 1
    assert_true(
        r.examined <= SIMD[.uint128, 1](2 * len(g) * (levels + 1) + 2 * count)
    )


def test_all_small_pairs() raises:
    var boxes = List[IntRect]()
    for x in range(-1, 2):
        for y in range(-1, 2):
            for u in range(x, 2):
                for v in range(y, 2):
                    boxes.append(IntRect(x, y, u, v))
    _check(boxes)
    for a in boxes:
        for b in boxes:
            _check([a.copy(), b.copy()])


def test_random_batches_and_reversed_order() raises:
    var s = UInt64(12801)
    for n in range(129):
        var g = List[IntRect]()
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            var a = Int(s % 71) - 35
            var b = Int((s >> 12) % 71) - 35
            var c = Int((s >> 24) % 71) - 35
            var d = Int((s >> 36) % 71) - 35
            g.append(IntRect(min(a, c), min(b, d), max(a, c), max(b, d)))
        _check(g)
        g.reverse()
        _check(g)


def test_high_peak_and_dense_output() raises:
    var g = List[IntRect]()
    for i in range(32769):
        g.append(IntRect(0, 2 * i, 1, 2 * i + 1))
    var r = rectangle_intersections(g)
    assert_equal(r.peak_active, len(g))
    assert_equal(len(r.pairs), 0)
    assert_true(r.examined < 1000000)
    _check(List[IntRect](length=257, fill=IntRect(0, 0, 0, 0)))


def test_nested_tops_and_shared_bottoms() raises:
    for n in [1, 2, 3, 4, 5, 8, 9, 31, 32, 33, 64, 65]:
        var g = List[IntRect]()
        for i in range(n):
            # Nested in y, leaving in another order than they arrive.
            g.append(IntRect(i, i, i + 1 + 7 * i % n, 3 * n - i))
        _check(g)
        for i in range(n):
            g[i] = IntRect(i // 3, 0, i // 3 + i % 4, 5 * i % n)
        _check(g)
        for i in range(n):
            g[i] = IntRect(-i, 2 * (n - i), i % 3, 2 * (n - i) + 1 + i % 5)
        _check(g)


def test_limits() raises:
    _check([])
    var b = 1000000000
    _check(
        [IntRect(-b, -b, b, b), IntRect(b, b, b, b), IntRect(-b, -b, -b, -b)]
    )
    with assert_raises():
        _ = rectangle_intersections([IntRect(0, 1, 0, 0)])
    with assert_raises():
        _ = rectangle_intersections([IntRect(0, 0, Int.max, 0)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
