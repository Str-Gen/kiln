"""Lengauer–Tarjan with balanced links. See docs/blue1/immediate_dominators.md."""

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


struct _LinkedForest(Movable):
    """Minimum semidominator labels over a growing forest.

    Path compression runs on virtual trees, each at most logarithmic in
    depth. The virtual tree of a root is a chain of subtrees along _child
    with their vertex counts in _size. Slot n ends every chain.
    """

    var _link: List[Int]
    var _label: List[Int]
    var _child: List[Int]
    var _size: List[Int]
    var _path: List[Int]

    def __init__(out self, n: Int):
        self._link = List[Int](length=n + 1, fill=-1)
        self._label = List[Int](length=n + 1, fill_with=lambda i: i)
        self._child = List[Int](length=n + 1, fill=n)
        self._size = List[Int](length=n + 1, fill=1)
        self._size[n] = 0
        self._path = List[Int]()

    def evaluate(mut self, v: Int, semi: List[Int]) -> Int:
        # A vertex minimizing semi on the linked path to v. A tie with the
        # current root is possible and harmless, see the document.
        if self._link[v] < 0:
            return self._label[v]
        var u = v
        while self._link[self._link[u]] >= 0:
            self._path.append(u)
            u = self._link[u]
        while self._path:
            var w = self._path.pop()
            var p = self._link[w]
            if semi[self._label[p]] < semi[self._label[w]]:
                self._label[w] = self._label[p]
            self._link[w] = self._link[p]
        var a = self._label[self._link[v]]
        var b = self._label[v]
        return a if semi[a] < semi[b] else b

    def link(mut self, parent: Int, w: Int, semi: List[Int]):
        # Rebuild w's chain so labels do not increase in semi towards it,
        # then attach the smaller of both chains below the parent.
        var end = len(self._size) - 1
        var best = semi[self._label[w]]
        var s = w
        while best < semi[self._label[self._child[s]]]:
            var c = self._child[s]
            var d = self._child[c]
            if self._size[s] + self._size[d] >= 2 * self._size[c]:
                self._link[c] = s
                self._child[s] = d
            else:
                self._size[c] = self._size[s]
                self._link[s] = c
                s = c
        self._label[s] = self._label[w]
        self._size[parent] += self._size[w]
        if self._size[parent] < 2 * self._size[w]:
            s, self._child[parent] = self._child[parent], s
        while s != end:
            self._link[s] = parent
            s = self._child[s]


def immediate_dominators[
    G: DirectedGraph
](graph: G, entry: Int) raises -> List[Int]:
    """Own closest strict dominators in a borrowed stable directed graph.

    Set the entry to itself and unreachable slots to -1. Reject invalid
    entries (including empty graphs) and sizes outside GraphTranspose
    limits. Worst-case O(1+(V+E)α(V+E,V)) time for the inverse Ackermann
    function α and O(1+V+E) scratch.
    """
    var n = graph.vertex_count()
    if entry < 0 or entry >= n:
        raise Error("invalid dominator entry")
    var incoming = GraphTranspose(graph)
    var parent = List[Int](length=n, fill=-1)
    # The last slot is below every semidominator and ends chain scans.
    var semi = List[Int](length=n + 1, fill=-1)
    var order = _preorder(graph, entry, semi, parent)
    var forest = _LinkedForest(n)
    var head = List[Int](length=n, fill=-1)
    var following = List[Int](length=n, fill=-1)
    var result = List[Int](length=n, fill=-1)
    result[entry] = entry
    for i in range(len(order) - 1, 0, -1):
        var w = order[i]
        # Unprocessed vertices still store their DFS number. For later
        # predecessors use the minimum over their linked ancestor path.
        for j in range(incoming.graph().out_degree(w)):
            var v = incoming.graph().neighbor_at(w, j)
            if semi[v] < 0:
                continue
            var best = forest.evaluate(v, semi)
            semi[w] = min(semi[w], semi[best])
        var s = order[semi[w]]
        following[w] = head[s]
        head[s] = w
        var p = parent[w]
        forest.link(p, w, semi)

        # The link completes paths to p in this child subtree.
        var v = head[p]
        head[p] = -1
        while v >= 0:
            var u = forest.evaluate(v, semi)
            result[v] = u if semi[u] < semi[v] else p
            v = following[v]

    for i in range(1, len(order)):
        var v = order[i]
        if result[v] != order[semi[v]]:
            result[v] = result[result[v]]
    return result^
