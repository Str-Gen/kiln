"""Validate Wilson walks with controlled digits and rooted edge witnesses."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true

from datastructures import (
    MT19937,
    RandomWordEngine,
    SampledTree,
    SpanningTreeError,
    SplitMix64,
    UndirectedEdge,
    connected_components,
    random_spanning_tree,
)

comptime E = UndirectedEdge
comptime Failure = SpanningTreeError


@fieldwise_init
struct _Digits[low: UInt64, high: UInt64](RandomWordEngine):
    comptime min_word = Self.low
    comptime max_word = Self.high
    var digits: List[UInt64]
    var cursor: Int

    def next_word(mut self) -> UInt64:
        var digit = self.digits[self.cursor]
        self.cursor += 1
        return digit


def _check(n: Int, edges: List[E], root: Int, tree: SampledTree) raises:
    assert_equal(len(tree.parent), n)
    assert_equal(len(tree.parent_edge), n)
    assert_equal(tree.parent[root], root)
    assert_equal(tree.parent_edge[root], -1)
    var used = List[Bool](length=len(edges), fill=False)
    for v in range(n):
        if v == root:
            continue
        var i = tree.parent_edge[v]
        assert_true(0 <= i < len(edges))
        assert_true(not used[i])
        used[i] = True
        var p = tree.parent[v]
        assert_true(0 <= p < n and p != v)
        assert_true(
            (edges[i].u == v and edges[i].v == p)
            or (edges[i].v == v and edges[i].u == p)
        )
        var at = v
        for _ in range(n - 1):
            at = tree.parent[at]
            if at == root:
                break
        assert_equal(at, root)


def test_loop_erasure_and_replay() raises:
    var edges: List[E] = [E(0, 1), E(1, 2), E(2, 0)]
    # Walk 1 -> 2 -> 1 -> 0. Start 2 again and choose 0.
    var words: List[UInt64] = [42, UInt64.max, 0, 0, UInt64.max, 77]
    var tree = random_spanning_tree(3, edges, 0, Span(words)[1:])
    assert_equal(tree.parent, [0, 0, 0])
    assert_equal(tree.parent_edge, [-1, 0, 2])
    assert_equal(tree.words_used, 4)
    for k in range(4):
        with assert_raises(error=Failure.exhausted(k)):
            _ = random_spanning_tree(3, edges, 0, Span(words)[1 : 1 + k])
    var stalled: List[UInt64] = [UInt64.max, 0, UInt64.max, 0]
    with assert_raises(error=Failure.exhausted(4)):
        _ = random_spanning_tree(3, edges, 0, Span(stalled))


def test_small_alphabets_rejections_and_parallel_ids() raises:
    var edges: List[E] = [E(0, 1), E(1, 0), E(0, 1)]
    # B=2. Reject 11, then use 10 for the third parallel edge.
    var binary = _Digits[10, 11]([11, 11, 11, 10], 0)
    var tree = random_spanning_tree(2, edges, 0, binary, max_words=4)
    assert_equal(tree.parent_edge, [-1, 2])
    assert_equal(tree.words_used, 4)
    assert_equal(binary.cursor, 4)
    var short = _Digits[10, 11]([11, 11, 11], 0)
    with assert_raises(error=Failure.exhausted(3)):
        _ = random_spanning_tree(2, edges, 0, short, max_words=3)
    assert_equal(short.cursor, 3)
    var stream = _Digits[4, 10]([10, 10, 7], 0)
    var middle = random_spanning_tree(2, edges, 0, stream, max_words=3)
    assert_equal(middle.parent_edge, [-1, 1])
    assert_equal(stream.cursor, 3)
    var tape: List[UInt64] = [UInt64.max, 0, 1]
    var first = random_spanning_tree(2, edges, 0, Span(tape))
    assert_equal(first.parent_edge, [-1, 0])
    assert_equal(first.words_used, 2)
    var loops: List[E] = [E(1, 1), E(1, 0)]
    var loop_source = _Digits[0, 2]([0, 1, 2], 0)
    var last = random_spanning_tree(2, loops, 0, loop_source, max_words=3)
    assert_equal(last.parent_edge, [-1, 1])
    assert_equal(last.words_used, 3)


def test_validation_and_forced_walks() raises:
    var source = _Digits[5, 6]([4, 7], 0)
    with assert_raises(error=Failure.invalid_budget()):
        _ = random_spanning_tree(1, [], 0, source, max_words=-1)
    with assert_raises(error=Failure.invalid_graph()):
        _ = random_spanning_tree(3, [E(3, 0)], 0, source, max_words=5)
    with assert_raises(error=Failure.invalid_root()):
        _ = random_spanning_tree(2, [E(0, 1)], 2, source, max_words=5)
    with assert_raises():
        _ = random_spanning_tree(0, [], 0, source, max_words=5)
    with assert_raises(error=Failure.disconnected()):
        _ = random_spanning_tree(3, [E(0, 1), E(2, 2)], 0, source, max_words=5)
    _check(1, [], 0, random_spanning_tree(1, [], 0, source, max_words=0))
    var star: List[E] = [E(2, 0), E(2, 1), E(2, 3)]
    var tree = random_spanning_tree(4, star, 2, source, max_words=0)
    _check(4, star, 2, tree)
    assert_equal(tree.words_used, 0)
    assert_equal(source.cursor, 0)
    for i in range(2):
        with assert_raises(error=Failure.invalid_word(0)):
            _ = random_spanning_tree(4, star, 1, source, max_words=1)
        assert_equal(source.cursor, i + 1)


def test_all_small_connected_graphs_and_roots() raises:
    var engine = MT19937(109)
    for mask in range(1024):
        var edges = List[E]()
        var bit = 1
        for u in range(5):
            for v in range(u + 1, 5):
                if mask & bit:
                    edges.append(E(v, u))
                bit *= 2
        if connected_components(5, edges) != [0, 0, 0, 0, 0]:
            continue
        for root in range(5):
            var tree = random_spanning_tree(
                5, edges, root, engine, max_words=1024
            )
            assert_true(0 <= tree.words_used <= 1024)
            _check(5, edges, root, tree)


def test_tiny_graph_frequencies() raises:
    var engine = SplitMix64(20261229)
    var triangle: List[E] = [E(0, 1), E(1, 2), E(2, 0)]
    var counts = [0, 0, 0]
    for _ in range(12000):
        var tree = random_spanning_tree(3, triangle, 0, engine, max_words=128)
        _check(3, triangle, 0, tree)
        var missing = 3 - tree.parent_edge[1] - tree.parent_edge[2]
        counts[missing] += 1
    for value in counts:
        assert_true(3700 < value < 4300)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
