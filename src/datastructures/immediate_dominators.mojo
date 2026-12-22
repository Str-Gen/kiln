"""Lengauer–Tarjan with path compression. See docs/blue1/immediate_dominators.md."""

from .graph import DirectedGraph
from .graph_algorithms import _DFSFrame
from .graph_transpose import GraphTranspose


def _preorder[
    G: DirectedGraph
](g: G, root: Int, mut number: List[Int], mut parent: List[Int]) raises -> List[
    Int
]:
    var n = len(number)
    var order = List[Int](capacity=n)
    var stack = List[_DFSFrame](capacity=n)
    number[root] = 0
    order.append(root)
    stack.append(_DFSFrame(root, 0))
    while len(stack):
        var top = len(stack) - 1
        var u = stack[top].vertex
        var i = stack[top].next_edge
        if i == g.out_degree(u):
            _ = stack.pop()
            continue
        stack[top].next_edge += 1
        var v = g.neighbor_at(u, i)
        if number[v] < 0:
            parent[v] = u
            number[v] = len(order)
            order.append(v)
            stack.append(_DFSFrame(v, 0))
    return order^


def _evaluate(
    v: Int,
    semi: List[Int],
    mut link: List[Int],
    mut label: List[Int],
    mut path: List[Int],
) -> Int:
    # Each link skips a segment whose minimum semi is at label.
    # Exclude the current forest root, except for a singleton path.
    var u = v
    while link[u] >= 0 and link[link[u]] >= 0:
        path.append(u)
        u = link[u]
    while len(path):
        var w = path.pop()
        var p = link[w]
        if semi[label[p]] < semi[label[w]]:
            label[w] = label[p]
        link[w] = link[p]
    return label[v]


def immediate_dominators[
    G: DirectedGraph
](graph: G, entry: Int) raises -> List[Int]:
    """Own closest strict dominators in a borrowed stable directed graph.

    Set the entry to itself and unreachable slots to -1. Reject invalid
    entries (including empty graphs) and sizes outside GraphTranspose
    limits. Worst-case O((V+E) log(V+1)) time and O(V+E) scratch.
    """
    var n = graph.vertex_count()
    if entry < 0 or entry >= n:
        raise Error("invalid dominator entry")
    var incoming = GraphTranspose(graph)
    var parent = List[Int](length=n, fill=-1)
    var semi = List[Int](length=n, fill=-1)
    var order = _preorder(graph, entry, semi, parent)
    var label = List[Int](length=n, fill=-1)
    for u in order:
        label[u] = u
    var link = List[Int](length=n, fill=-1)
    var head = List[Int](length=n, fill=-1)
    var following = List[Int](length=n, fill=-1)
    var result = List[Int](length=n, fill=-1)
    var path = List[Int](capacity=len(order))
    result[entry] = entry
    for i in range(len(order) - 1, 0, -1):
        var w = order[i]
        # Unprocessed vertices still store their DFS number. For later
        # predecessors use the minimum over their linked ancestor path.
        for j in range(incoming.graph().out_degree(w)):
            var v = incoming.graph().neighbor_at(w, j)
            if semi[v] < 0:
                continue
            var best = _evaluate(v, semi, link, label, path)
            semi[w] = min(semi[w], semi[best])
        var s = order[semi[w]]
        following[w] = head[s]
        head[s] = w
        var p = parent[w]
        link[w] = p

        # The link completes paths to p in this child subtree.
        var v = head[p]
        head[p] = -1
        while v >= 0:
            var u = _evaluate(v, semi, link, label, path)
            result[v] = u if semi[u] < semi[v] else p
            v = following[v]

    for i in range(1, len(order)):
        var v = order[i]
        if result[v] != order[semi[v]]:
            result[v] = result[result[v]]
    return result^
