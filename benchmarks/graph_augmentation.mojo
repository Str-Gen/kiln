"""Time graph operations on prebuilt edge lists, including owned results."""

from std.benchmark import black_box, keep
from std.testing import assert_equal, assert_true

from datastructures import (
    BetweennessCut,
    MT19937,
    UndirectedEdge,
    augment_biconnected_planar,
    betweenness_clustering,
    connecting_edges,
    is_planar_rotation,
    planarity,
    random_spanning_tree,
)
from value_timing import header, measure

comptime Edge = UndirectedEdge


def _time(mode: Int, n: Int, run: Some[def() raises -> UInt64]) raises:
    var work = n * n if mode >= 5 else n
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, run, repetitions=max(2, 4096 // work))


def _digest(edges: List[Edge]) -> UInt64:
    var result = UInt64(len(edges))
    for edge in edges:
        result = result * 257 + UInt64(edge.u * 31 + edge.v)
    return result


def _components(mode: Int, n: Int, edges: List[Edge], expected: Int) raises:
    assert_equal(len(connecting_edges(n, edges)), expected)

    def plan() raises {n, edges} -> UInt64:
        return _digest(connecting_edges(n, black_box(edges)))

    _time(mode, n, plan)


def _planar(mode: Int, n: Int, edges: List[Edge]) raises:
    var drawing = planarity(n, edges)
    var checked = augment_biconnected_planar(n, edges, drawing.rotation)
    assert_true(is_planar_rotation(n, checked.edges, checked.rotation))

    def augment() raises {n, edges, drawing} -> UInt64:
        var result = augment_biconnected_planar(
            n, black_box(edges), drawing.rotation
        )
        keep(result.rotation)
        return _digest(result.edges)

    _time(mode, n, augment)


def _cut(n: Int, path: List[Edge]) raises:
    def stop(candidate: BetweennessCut, ids: List[Int]) raises {n} -> Bool:
        return len(ids) == n - 3

    assert_equal(len(betweenness_clustering(n, path, stop_when=stop).cuts), 2)

    def split() raises {n, path, stop} -> UInt64:
        var result = betweenness_clustering(n, black_box(path), stop_when=stop)
        var code = UInt64(0)
        for cut in result.cuts:
            code = code * 257 + UInt64(cut.edge_id)
        for vertex in result.labels:
            code = code * 257 + UInt64(vertex)
        for edge in result.remaining:
            code = code * 257 + UInt64(edge)
        return code

    _time(5, n, split)


def _sample(n: Int, cycle: List[Edge]) raises:
    var initial = MT19937(109)

    def sample() raises {initial, n, cycle} -> UInt64:
        var engine = initial.copy()
        var tree = random_spanning_tree(
            n, black_box(cycle), 0, engine, max_words=64 * n * n
        )
        var code = UInt64(tree.words_used)
        for vertex in tree.parent:
            code = code * 257 + UInt64(vertex)
        return code

    _time(6, n, sample)


def main() raises:
    header()
    for n in [7, 65, 257, 4097]:
        var path = List[Edge]()
        var star = List[Edge]()
        var chains = List[Edge]()
        for v in range(1, n):
            path.append(Edge(v - 1, v))
            star.append(Edge(0, v))
            if v >= 3:
                chains.append(Edge(v - 3, v))
        _components(0, n, List[Edge](), n - 1)
        _components(1, n, chains, 2)
        _components(2, n, path, 0)
        _planar(3, n, path)
        _planar(4, n, star)
        if n <= 257:
            _cut(n, path)
            path.append(Edge(n - 1, 0))
            _sample(n, path)
