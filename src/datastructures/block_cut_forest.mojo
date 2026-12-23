"""Block incidences and vertex deletion queries. See docs/blue1/block_cut_forest.md."""

from .graph import _MAX_VERTICES
from .graph_blocks import GraphBlocks, graph_blocks
from .tree_queries import RootedForest
from .undirected_components import UndirectedEdge, _incidence


def _parents(
    n: Int, edges: List[UndirectedEdge], block: List[Int], count: Int
) raises -> List[Int]:
    # Scan by vertex. The last vertex seen in a block removes every
    # duplicate incidence, including the second endpoint of a loop.
    var rows = _incidence(n, edges)
    var adj = List[List[Int]](length=n + count, fill=List[Int]())
    var last = List[Int](length=count, fill=-1)
    for u in range(n):
        for i in rows[u]:
            var b = block[i]
            if last[b] != u:
                last[b] = u
                adj[u].append(n + b)
                adj[n + b].append(u)

    var parents = List[Int](length=n + count, fill=-2)
    var stack = List[Int]()
    for root in range(n):
        if parents[root] != -2:
            continue
        parents[root] = -1
        stack.append(root)
        while len(stack):
            var u = stack.pop()
            for v in adj[u]:
                if parents[u] == v:
                    continue
                if parents[v] != -2:
                    raise Error("cyclic block incidence")
                parents[v] = u
                stack.append(v)
    return parents^


struct BlockCutForest(Copyable, Movable):
    """Own the expanded block-cut forest for a fixed multigraph.

    Build, copy and storage O(V+E+1). The forest view expires on move,
    replacement or destruction. Queries take O(log(degree(x)+2))
    worst-case time with O(1) scratch for removed vertex x.
    """

    var _blocks: GraphBlocks
    var _forest: RootedForest
    var _children: List[List[Int]]

    def __init__(out self, n: Int, edges: List[UndirectedEdge]) raises:
        """Borrow input. Reject bad sizes and endpoints. Empty is valid."""
        var blocks = graph_blocks(n, edges)
        var count = 0
        for b in blocks.block:
            count = max(count, b + 1)
        if count > _MAX_VERTICES - n:
            raise Error("too many block-cut nodes")
        var parent = _parents(n, edges, blocks.block, count)
        var tree = RootedForest(parent)
        # Each component starts at an original vertex. Its block nodes
        # are children of original vertices, listed by subtree start.
        var children = List[List[Int]](length=n, fill=List[Int]())
        for pos in range(len(tree)):
            var node = tree.vertex_at(pos)
            if node >= n:
                children[tree.parent(node)].append(pos)
        self._forest = tree^
        self._children = children^
        self._blocks = blocks^

    def vertex_count(self) -> Int:
        """Original vertex count in O(1)."""
        return len(self._children)

    def block_count(self) -> Int:
        """Number of edge blocks in O(1), including loop blocks."""
        return len(self._forest) - self.vertex_count()

    def forest(self) -> ref[self._forest] RootedForest:
        """Borrow the rooted vertex-block incidence forest in O(1)."""
        return self._forest

    def block_node(self, i: Int) raises -> Int:
        """Return the block node of input edge i in O(1). Bad index raises."""
        if i < 0 or i >= len(self._blocks.block):
            raise Error("invalid block edge")
        return self.vertex_count() + self._blocks.block[i]

    def _check(self, v: Int) raises:
        if v < 0 or v >= self.vertex_count():
            raise Error("invalid original vertex")

    def is_articulation(self, v: Int) raises -> Bool:
        """Does deleting v increase the component count? O(1). Bad ID raises."""
        self._check(v)
        return self._blocks.articulation[v]

    def _branch(self, x: Int, v: Int) raises -> Int:
        # Distinct v and x in the same component. Outside x's subtree
        # is a single parent-side branch, numbered -1.
        var start, end = self._forest.subtree_range(x)
        var p = self._forest.position(v)
        if p < start or p >= end:
            return -1
        ref children = self._children[x]
        var lo = 0
        var hi = len(children)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if children[mid] <= p:
                lo = mid + 1
            else:
                hi = mid
        return lo - 1

    def separates(self, a: Int, b: Int, x: Int) raises -> Bool:
        """True if surviving endpoints lose connectivity. Invalid ID raises."""
        self._check(a)
        self._check(b)
        self._check(x)
        if a == x or b == x or a == b or not self._blocks.articulation[x]:
            return False
        var root = self._forest.root(x)
        if self._forest.root(a) != root or self._forest.root(b) != root:
            return False
        return self._branch(x, a) != self._branch(x, b)

    def connected_after_removal(self, a: Int, b: Int, x: Int) raises -> Bool:
        """Connectivity after deleting x. False for removed endpoints.

        Reject any invalid original ID, even when a or b is x.
        """
        var cut = self.separates(a, b, x)
        return (
            a != x
            and b != x
            and not cut
            and self._forest.root(a) == self._forest.root(b)
        )
