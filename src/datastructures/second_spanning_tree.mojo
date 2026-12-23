"""Best distinct spanning tree via one exchange. See docs/blue1/second_spanning_tree.md."""

from .weighted_graph_algorithms import WeightedEdge, _select_forest
from .tree_queries import BinaryLiftingLCA

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct SecondSpanningTree(Copyable, Movable):
    """Two owned lists of input edge IDs and exact signed 128-bit weights.

    The alternative replaces removed by added at the same list position.
    Copying takes O(1+V) time and space.
    """

    var minimum: List[Int]
    var minimum_weight: _W
    var alternative: List[Int]
    var weight: _W
    var added: Int
    var removed: Int


def _heavier(edges: List[WeightedEdge], a: Int, b: Int) -> Int:
    if a < 0:
        return b
    if b < 0:
        return a
    if edges[a].weight == edges[b].weight:
        return min(a, b)
    return a if edges[a].weight > edges[b].weight else b


def _toward(
    index: BinaryLiftingLCA,
    high: List[Int],
    edges: List[WeightedEdge],
    start: Int,
    ancestor: Int,
) -> Int:
    var n = len(index._forest)
    var delta = index._forest._depth[start] - index._forest._depth[ancestor]
    var current = start
    var result = -1
    var base = 0
    while delta:
        if delta & 1:
            result = _heavier(edges, result, high[base + current])
            current = index._up[base + current]
        base += n
        delta >>= 1
    return result


def second_spanning_tree(
    n: Int, edges: List[WeightedEdge]
) raises -> Optional[SecondSpanningTree]:
    """Find a minimum-weight spanning tree distinct from canonical Kruskal.

    Allow ties, signed weights, loops and parallel undirected edges. Give
    None for fewer than two trees, including empty and disconnected input.
    Borrow edges. Reject invalid IDs, sizes or unrepresentable jump tables.
    O(1+V log(V+1)+E log(E+1)) time and O(1+E+V log(V+1)) space.
    """
    var tree, count = _select_forest(n, Span(edges))
    if count != 1 or n <= 1 or len(tree) == len(edges):
        return None
    var adj = List[List[Int]](capacity=n)
    for _ in range(n):
        adj.append(List[Int]())
    var used = List[Bool](length=len(edges), fill=False)
    var total = _W(0)
    for i in tree:
        used[i] = True
        total += _W(edges[i].weight)
        adj[edges[i].source].append(i)
        adj[edges[i].destination].append(i)
    var parents = List[Int](length=n, fill=-1)
    var incoming = List[Int](length=n, fill=-1)
    var stack: List[Int] = [0]
    while len(stack):
        var u = stack.pop()
        for i in adj[u]:
            if incoming[u] == i:
                continue
            var v = (
                edges[i].destination if edges[i].source
                == u else edges[i].source
            )
            parents[v] = u
            incoming[v] = i
            stack.append(v)
    var index = BinaryLiftingLCA(parents)
    var high = List[Int](length=len(index._up), fill=-1)
    for u in range(n):
        high[u] = incoming[u]
    for level in range(1, index._levels):
        var base = (level - 1) * n
        for u in range(n):
            var p = index._up[base + u]
            if p >= 0:
                high[base + n + u] = _heavier(
                    edges, high[base + u], high[base + p]
                )
    var best = _W.max
    var added = -1
    var removed = -1
    for i in range(len(edges)):
        ref e = edges[i]
        if used[i] or e.source == e.destination:
            continue
        var root = index.lca(e.source, e.destination).value()
        var a = _toward(index, high, edges, e.source, root)
        var b = _toward(index, high, edges, e.destination, root)
        var old = _heavier(edges, a, b)
        var candidate = total + _W(e.weight) - _W(edges[old].weight)
        if candidate < best:
            best = candidate
            added = i
            removed = old
    if added < 0:
        return None
    var alternate = tree.copy()
    for i in range(len(tree)):
        if tree[i] == removed:
            alternate[i] = added
            break
    return SecondSpanningTree(tree^, total, alternate^, best, added, removed)
