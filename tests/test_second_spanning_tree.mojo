from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import WeightedEdge, second_spanning_tree, kruskal

comptime _W = SIMD[DType.int128, 1]


def _tree(n: Int, edges: List[WeightedEdge], mask: Int) -> Bool:
    var seen = 1
    var count = 0
    for i in range(len(edges)):
        count += (mask >> i) & 1
    if count != n - 1:
        return False
    for _ in range(n):
        for i in range(len(edges)):
            if mask & (1 << i):
                var pair = (1 << edges[i].source) | (1 << edges[i].destination)
                if pair & seen:
                    seen |= pair
    return seen == (1 << n) - 1


def _weight(edges: List[WeightedEdge], mask: Int) -> _W:
    var sum = _W(0)
    for i in range(len(edges)):
        if mask & (1 << i):
            sum += _W(edges[i].weight)
    return sum


def _mask(ids: List[Int], m: Int) raises -> Int:
    var mask = 0
    for i in ids:
        assert_true(0 <= i and i < m and not (mask & (1 << i)))
        mask |= 1 << i
    return mask


def _check(n: Int, edges: List[WeightedEdge]) raises:
    var low = _W.max
    var second = _W.max
    for mask in range(1 << len(edges)):
        if _tree(n, edges, mask):
            var w = _weight(edges, mask)
            if w < low:
                second = low
                low = w
            elif w < second:
                second = w
    var r = second_spanning_tree(n, edges)
    assert_true(Bool(r) == (second < _W.max))
    if r:
        ref a = r.value()
        var base = _mask(a.minimum, len(edges))
        var other = _mask(a.alternative, len(edges))
        assert_true(_tree(n, edges, base) and _tree(n, edges, other))
        assert_true(_weight(edges, base) == low and a.minimum_weight == low)
        assert_true(_weight(edges, other) == second and a.weight == second)
        assert_true((base & ~other) == (1 << a.removed))
        assert_true((other & ~base) == (1 << a.added))
        if low >= _W(Int64.min) and low <= _W(Int64.max):
            assert_equal(a.minimum, kruskal(n, edges).edge_indices)


def test_all_ternary_edges() raises:
    for code in range(729):
        var x = code
        var edges = List[WeightedEdge]()
        for i in range(4):
            for j in range(i):
                if x % 3:
                    edges.append(WeightedEdge(i, j, Int64(x % 3 * 2 - 3)))
                x //= 3
        _check(4, edges)


def test_exhaustive_multigraph_subsets() raises:
    var s = UInt64(12001)
    for _ in range(256):
        var g = List[WeightedEdge]()
        for _ in range(10):
            s = s * 6364136223846793005 + 1442695040888963407
            g.append(
                WeightedEdge(
                    Int((s >> 17) % 5),
                    Int((s >> 36) % 5),
                    Int64((s >> 51) % 15) - 7,
                )
            )
        _check(5, g)


def test_extremes_ties_and_rejections() raises:
    _check(0, [])
    _check(1, [WeightedEdge(0, 0, -1)])
    _check(2, [WeightedEdge(1, 0, Int64.min), WeightedEdge(0, 1, Int64.max)])
    for w in [Int64.min, Int64.max]:
        _check(
            3,
            [
                WeightedEdge(0, 1, w),
                WeightedEdge(1, 2, w),
                WeightedEdge(0, 2, w),
            ],
        )
    var r = second_spanning_tree(
        3,
        [
            WeightedEdge(0, 1, 1),
            WeightedEdge(1, 2, 1),
            WeightedEdge(2, 0, 1),
            WeightedEdge(0, 1, 1),
        ],
    )
    assert_equal(r.value().added, 2)
    assert_equal(r.value().removed, 0)
    with assert_raises():
        _ = second_spanning_tree(0, [WeightedEdge(0, 0, 1)])
    with assert_raises():
        _ = second_spanning_tree(-1, [])


def test_deep_path() raises:
    var g = List[WeightedEdge]()
    for i in range(65536):
        g.append(WeightedEdge(i, i + 1, Int64(i)))
    g.append(WeightedEdge(65536, 0, 65536))
    var r = second_spanning_tree(65537, g)
    assert_equal(r.value().removed, 65535)
    assert_equal(r.value().added, 65536)
    assert_true(r.value().weight == r.value().minimum_weight + 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
