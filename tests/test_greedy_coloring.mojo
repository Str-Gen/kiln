from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    greedy_coloring,
    smallest_last_order,
)

comptime E = UndirectedEdge


def _check(g: SimpleUndirectedGraph, order: List[Int]) raises -> Int:
    var result = greedy_coloring(g, order)
    var n = g.vertex_count()
    var model = List[Int](length=n, fill=-1)
    var used = Set[Int]()
    for u in order:
        var forbidden = Set[Int]()
        for v in g.neighbors(u):
            if model[v] != -1:
                forbidden.add(model[v])
        var color = 0
        while color in forbidden:
            color += 1
        model[u] = color
        used.add(color)
    assert_equal(result.colors, model)
    assert_equal(result.color_count, len(used))
    for u in range(n):
        for v in g.neighbors(u):
            assert_true(result.colors[u] != result.colors[v])
    return result.color_count


def _order(n: Int, code: Int) -> List[Int]:
    var left = List[Int]()
    for i in range(n):
        left.append(i)
    var rest = code
    var out_list = List[Int]()
    for j in range(n, 0, -1):
        out_list.append(left.pop(rest % j))
        rest //= j
    return out_list^


def test_all_orders_and_degeneracy() raises:
    var count = 1
    for n in range(6):
        count *= max(1, n)
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var bit = 0
            for v in range(n):
                for u in range(v):
                    if mask & (1 << bit):
                        edges.append(E(u, v))
                    bit += 1
            var g = SimpleUndirectedGraph(n, edges)
            for code in range(count):
                _ = _check(g, _order(n, code))
            var best = smallest_last_order(g)
            assert_true(_check(g, best.order) <= best.degeneracy + 1)


def test_crown_graph_and_reordered_inputs() raises:
    var n = 64
    var edges = List[E]()
    var alternate = List[Int]()
    var grouped = List[Int]()
    for i in range(n):
        alternate.append(i)
        alternate.append(i + n)
        grouped.append(i)
        for j in range(n):
            if i != j:
                edges.append(E(i, j + n))
    for i in range(n):
        grouped.append(i + n)
    var g = SimpleUndirectedGraph(2 * n, edges)
    assert_equal(_check(g, alternate), 64)
    assert_equal(_check(g, grouped), 2)
    var result = greedy_coloring(g, grouped)
    grouped.clear()
    assert_equal(result.colors[0], 0)
    assert_equal(result.colors[n], 1)


def test_permutation_validation() raises:
    var g = SimpleUndirectedGraph(3, [E(1, 2)])
    var bad: List[List[Int]] = [
        [],
        [0, 1],
        [0, 1, 2, 0],
        [0, 1, 1],
        [0, -1, 1],
        [0, 1, 3],
        [Int.min, 1, 2],
        [0, 1, Int.max],
    ]
    for order in bad:
        var saved = order.copy()
        with assert_raises():
            _ = greedy_coloring(g, order)
        assert_equal(order, saved)
    assert_equal(greedy_coloring(g, [2, 1, 0]).colors, [0, 1, 0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
