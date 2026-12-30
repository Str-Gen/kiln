"""An independent color table, stdlib Deque and original input arc log."""
from std.collections.deque import Deque
from std.testing import assert_equal
from datastructures import AdjacencyListGraph, BFSEvent, BFSEventKind

comptime K = BFSEventKind
comptime Arcs = List[Tuple[Int, Int]]


def graph_from(n: Int, edges: Arcs) raises -> AdjacencyListGraph:
    var g = AdjacencyListGraph(n)
    for e in edges:
        g.add_edge(e[0], e[1])
    return g^


def model(
    n: Int, source: Int, edges: Arcs, limit: Int = Int.max
) raises -> List[BFSEvent]:
    var color = List[Int](length=n, fill=0)
    var q = Deque[Tuple[Int, Int]]()
    var result = List[BFSEvent]()
    for v in range(n):
        result.append(BFSEvent(K.initialize, v, -1, -1, -1))
    color[source] = 1
    result.append(BFSEvent(K.discover, source, -1, -1, 0))
    q.append((source, 0))
    while len(q):
        var u, d = q.popleft()
        result.append(BFSEvent(K.examine_vertex, u, -1, -1, d))
        var i = 0
        if d < limit:
            for e in edges:
                if e[0] != u:
                    continue
                var v = e[1]
                result.append(BFSEvent(K.examine_edge, u, v, i, d))
                if color[v]:
                    result.append(BFSEvent(K.non_tree_edge, u, v, i, d))
                    var kind = (
                        K.gray_target if color[v] == 1 else K.black_target
                    )
                    result.append(BFSEvent(kind, u, v, i, d))
                else:
                    result.append(BFSEvent(K.tree_edge, u, v, i, d))
                    result.append(BFSEvent(K.discover, v, -1, -1, d + 1))
                    q.append((v, d + 1))
                    color[v] = 1
                i += 1
        color[u] = 2
        result.append(BFSEvent(K.finish, u, -1, -1, d))
    return result^


def check(actual: List[BFSEvent], expected: List[BFSEvent]) raises:
    assert_equal(len(actual), len(expected))
    for i in range(len(expected)):
        assert_equal(actual[i].kind, expected[i].kind)
        assert_equal(actual[i].vertex, expected[i].vertex)
        assert_equal(actual[i].target, expected[i].target)
        assert_equal(actual[i].row_index, expected[i].row_index)
        assert_equal(actual[i].depth, expected[i].depth)
