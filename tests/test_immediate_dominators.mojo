from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    immediate_dominators,
)


def _reach[G: DirectedGraph](g: G, root: Int, excluded: Int) raises -> Int:
    if root == excluded:
        return 0
    var reached = 1 << root
    var pending: List[Int] = [root]
    while len(pending):
        var u = pending.pop()
        for i in range(g.out_degree(u)):
            var v = g.neighbor_at(u, i)
            if v != excluded and not (reached & (1 << v)):
                reached |= 1 << v
                pending.append(v)
    return reached


def _check[G: DirectedGraph](g: G, root: Int) raises:
    var n = g.vertex_count()
    var full = _reach(g, root, -1)
    var by_deletion = List[Int](length=n, fill=0)
    for u in range(n):
        var lost = full & ~_reach(g, root, u)
        for v in range(n):
            if lost & (1 << v):
                by_deletion[v] |= 1 << u

    # Start with every reachable vertex in each set and repeatedly
    # intersect predecessors until no set changes.
    var common = List[Int](length=n, fill=0)
    for v in range(n):
        if full & (1 << v):
            common[v] = full
    common[root] = 1 << root
    while True:
        var after = common.copy()
        for u in range(n):
            if not common[u]:
                continue
            for i in range(g.out_degree(u)):
                var v = g.neighbor_at(u, i)
                if v != root:
                    after[v] &= common[u] | (1 << v)
        if after == common:
            break
        common = after^
    assert_equal(common, by_deletion)

    var result = immediate_dominators(g, root)
    assert_equal(len(result), n)
    for v in range(n):
        if v == root:
            assert_equal(result[v], root)
        elif not common[v]:
            assert_equal(result[v], -1)
        else:
            assert_true(0 <= result[v] < n)
            assert_equal(common[result[v]], common[v] ^ (1 << v))


def test_all_small_digraphs_and_entries() raises:
    for n in range(1, 5):
        var slots = n * (n - 1 if n == 4 else n)
        for mask in range(1 << slots):
            var arcs = List[Tuple[Int, Int]]()
            var j = 0
            for u in range(n):
                for v in range(n):
                    if u == v and n == 4:
                        continue
                    if mask & (1 << j):
                        arcs.append((u, v))
                    j += 1
            var g = CSRGraph(n, arcs)
            for root in range(n):
                _check(g, root)


def test_overlapping_cycles_reordering_and_parallel_edges() raises:
    var seed = UInt64(4501)
    for r in range(257):
        var arcs = List[Tuple[Int, Int]]()
        var n = 2 + r % 14
        for _ in range(r % 64):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var u = Int(seed >> 32) % n
            var v = Int(seed >> 24) % n
            arcs.append((u, v))
        var g = CSRGraph(n, arcs)
        var h = AdjacencyListGraph(n)
        for j in range(len(arcs) - 1, -1, -1):
            h.add_edge(arcs[j][0], arcs[j][1])
            h.add_edge(arcs[j][0], arcs[j][1])
        for root in range(n):
            _check(g, root)
            assert_equal(
                immediate_dominators(g, root), immediate_dominators(h, root)
            )


def test_deep_compression_and_detached_result() raises:
    var n = 65537
    var g = AdjacencyListGraph(n + 1)
    for i in range(n - 1):
        g.add_edge(i, i + 1)
    g.add_edge(n - 1, 1)
    g.add_edge(n, 2)
    var original = immediate_dominators(g, 0)
    g.add_edge(0, n - 1)
    var edited = immediate_dominators(g, 0)
    for i in range(1, n):
        assert_equal(original[i], i - 1)
    assert_equal(original[n], -1)
    assert_equal(edited[n - 1], 0)
    assert_equal(edited[n], -1)


def test_bad_entry() raises:
    with assert_raises():
        _ = immediate_dominators(CSRGraph(0, []), 0)
    for root in [Int.min, -1, 3, Int.max]:
        with assert_raises():
            _ = immediate_dominators(CSRGraph(3, []), root)


def _by_deletion(g: AdjacencyListGraph, root: Int) raises -> List[Int]:
    # The closest strict dominator is the one with most dominators itself.
    var n = g.vertex_count()
    var strict = List[List[Int]](length=n, fill=List[Int]())
    var reachable = List[Bool](length=n, fill=False)
    for excluded in range(-1, n):
        var seen = List[Bool](length=n, fill=False)
        var pending = List[Int]()
        if excluded != root:
            pending.append(root)
            seen[root] = True
        while pending:
            var u = pending.pop()
            for v in g.neighbors(u):
                if v != excluded and not seen[v]:
                    seen[v] = True
                    pending.append(v)
        if excluded == -1:
            reachable = seen^
            continue
        for v in range(n):
            if reachable[v] and not seen[v] and v != excluded:
                strict[v].append(excluded)
    var result = List[Int](length=n, fill=-1)
    result[root] = root
    for v in range(n):
        for u in strict[v]:
            if result[v] == -1 or len(strict[u]) > len(strict[result[v]]):
                result[v] = u
    return result^


def test_balanced_links_on_larger_shapes() raises:
    # Chains, random trees, complete binary trees and combs, with back,
    # cross and forward arcs, reach every case of the chain rebuilding.
    var state = UInt64(4502)
    for shape in range(4):
        for n in [2, 3, 17, 64, 130]:
            for extra in [0, n // 4, n, 3 * n]:
                var g = AdjacencyListGraph(n)
                for i in range(1, n):
                    state = state * 6364136223846793005 + 1442695040888963407
                    var p = i - 1
                    if shape == 1:
                        p = Int((state >> 33) % UInt64(i))
                    elif shape == 2:
                        p = (i - 1) // 2
                    elif shape == 3:
                        p = i - 1 if i % 2 else max(0, i - 2)
                    g.add_edge(p, i)
                for _ in range(extra):
                    state = state * 6364136223846793005 + 1442695040888963407
                    g.add_edge(
                        Int((state >> 33) % UInt64(n)),
                        Int((state >> 13) % UInt64(n)),
                    )
                for root in [0, n // 2]:
                    assert_equal(
                        immediate_dominators(g, root), _by_deletion(g, root)
                    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
