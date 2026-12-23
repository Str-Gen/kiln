from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    DFSEvent,
    DFSEventKind,
    dfs_events,
    depth_first_search,
)

comptime K = DFSEventKind


def _walk(
    g: AdjacencyListGraph,
    u: Int,
    mut state: List[Int],
    mut parent: List[Int],
    mut events: List[DFSEvent],
) raises:
    state[u] = 1
    events.append(DFSEvent(K.discover, u, -1, -1))
    var index = 0
    for v in g.neighbors(u):
        var kind = K.cross_edge
        if state[v] == 0:
            kind = K.tree_edge
        elif state[v] == 1:
            kind = K.back_edge
        else:
            # Identify descendants by walking the known tree, without timestamps.
            var p = parent[v]
            while p >= 0:
                if p == u:
                    kind = K.forward_edge
                    break
                p = parent[p]
        events.append(DFSEvent(kind, u, v, index))
        if state[v] == 0:
            parent[v] = u
            _walk(g, v, state, parent, events)
        index += 1
    state[u] = 2
    events.append(DFSEvent(K.finish, u, -1, -1))


def _compare[G: DirectedGraph](g: G, expect: List[DFSEvent]) raises:
    var got = List[DFSEvent]()

    def collect(e: DFSEvent) {mut got} -> Bool:
        got.append(e)
        return True

    assert_true(dfs_events(g, collect))
    assert_equal(len(got), len(expect))
    for j in range(len(got)):
        assert_equal(got[j].kind, expect[j].kind)
        assert_equal(got[j].vertex, expect[j].vertex)
        assert_equal(got[j].target, expect[j].target)
        assert_equal(got[j].row_index, expect[j].row_index)


def _check(g: AdjacencyListGraph) raises:
    var n = g.vertex_count()
    var state = List[Int](length=n, fill=0)
    var parent = List[Int](length=n, fill=-1)
    var events = List[DFSEvent]()
    for u in range(n):
        if not state[u]:
            _walk(g, u, state, parent, events)
    assert_equal(len(events), 2 * n + g.edge_count())
    _compare(g, events)
    _compare(g.to_csr(), events)
    var original = depth_first_search(g)
    assert_equal(parent, original.parents)


def test_all_loop_inclusive_graphs_and_parallel() raises:
    for n in range(4):
        for mask in range(1 << (n * n)):
            var g = AdjacencyListGraph(n)
            for i in range(n * n - 1, -1, -1):
                if mask & (1 << i):
                    g.add_edge(i // n, i % n)
            _check(g)
    var h = AdjacencyListGraph(7)
    for a in [
        (0, 2),
        (0, 2),
        (2, 3),
        (3, 0),
        (0, 3),
        (0, 1),
        (1, 2),
        (1, 1),
        (5, 0),
    ]:
        h.add_edge(a[0], a[1])
    _check(h)


def test_every_cancel_position() raises:
    var g = CSRGraph(4, [(0, 1), (0, 1), (1, 1), (2, 1)])
    for stop in range(1, 14):
        var count = 0

        def visit(e: DFSEvent) {mut count, imm stop} -> Bool:
            count += 1
            return count != stop

        var complete = dfs_events(g, visit)
        assert_equal(complete, stop > 12)
        assert_equal(count, min(stop, 12))


def test_deep_path_without_recursion() raises:
    var n = 150000
    var pairs = List[Tuple[Int, Int]](capacity=n)
    for i in range(n - 1):
        pairs.append((i, i + 1))
    pairs.append((n - 1, 0))
    var g = CSRGraph(n, pairs)
    var depth = 0
    var total = 0
    var ok = True

    def check(e: DFSEvent) {mut depth, mut total, mut ok, imm n} -> Bool:
        if e.kind == K.discover:
            ok = ok and e.vertex == depth
            depth += 1
        elif e.kind == K.finish:
            depth -= 1
            ok = ok and e.vertex == depth
        elif e.kind == K.tree_edge:
            ok = ok and e.vertex == depth - 1 and e.target == depth
        else:
            ok = (
                ok
                and e.kind == K.back_edge
                and depth == n
                and e.vertex == n - 1
                and e.target == 0
            )
        total += 1
        return ok

    assert_true(dfs_events(g, check))
    assert_true(ok)
    assert_equal(depth, 0)
    assert_equal(total, 3 * n)


@fieldwise_init
struct _FailingGraph(DirectedGraph):
    var n: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, vertex: Int) raises -> Int:
        return 1

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        raise Error("unavailable row")


def test_access_failure_and_immediate_cancellation() raises:
    var calls = 0

    def accept(e: DFSEvent) {mut calls} -> Bool:
        calls += 1
        return True

    with assert_raises():
        _ = dfs_events(_FailingGraph(Int.max), accept)
    assert_equal(calls, 0)
    with assert_raises():
        _ = dfs_events(_FailingGraph(1), accept)
    assert_equal(calls, 1)

    def cancel(e: DFSEvent) -> Bool:
        return False

    assert_false(dfs_events(_FailingGraph(1), cancel))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
