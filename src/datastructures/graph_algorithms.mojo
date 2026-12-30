"""Scalar directed traversals; CLRS fourth edition §§20.2–20.4.

See docs/graph-algorithms.md for ordering, invariants and complexity proofs.
"""

from ._parent_path import _parent_path
from .graph import DirectedGraph


@fieldwise_init
struct BFSResult(Copyable, Movable):
    """Owned breadth-first snapshot; no graph references or invalidation.

    distances[v] is the minimum edge count from the source, or -1 if unreachable.
    parents[v] is the discovery predecessor, or -1 for source/unreachable.
    order lists reachable vertices in discovery (FIFO) order, source first.
    Lists are independent of the graph; copy O(V+1), move O(1), storage O(V+1).
    Public fields may be edited by the owner; the invariants describe results
    returned by breadth_first_search before caller edits.
    """

    var distances: List[Int]
    var parents: List[Int]
    var order: List[Int]

    def path_to(self, vertex: Int) raises -> List[Int]:
        """Own the vertices of a shortest path from the source to vertex.

        Both ends are included. The source gives itself and an unreachable
        vertex gives []. Raise for an invalid vertex. O(1+path
        length) time and space. No references escape.
        """
        if vertex < 0 or vertex >= len(self.distances):
            raise Error("path target out of range")
        return _parent_path(self.parents, self.distances[vertex] >= 0, vertex)


def breadth_first_search[
    G: DirectedGraph
](graph: G, source: Int) raises -> BFSResult:
    """Borrow graph and return owned unweighted shortest paths from source.

    Require source in [0,V); invalid sources (including every source for empty
    graphs) raise before allocation. Follow outgoing insertion order for built-in
    graphs; first discovery breaks parent ties. Loops/parallel edges are allowed.
    O(V+E+1) worst-case time, O(V+1) total result/work storage under DirectedGraph
    access bounds. Graph unchanged; allocation failure follows stdlib behavior.
    """
    var n = graph.vertex_count()
    if source < 0 or source >= n:
        raise Error("BFS source vertex ID out of range")
    var distances = List[Int](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var order = List[Int](capacity=n)
    distances[source] = 0
    order.append(source)
    var head = 0
    while head < len(order):
        var vertex = order[head]
        head += 1
        for edge in range(graph.out_degree(vertex)):
            var destination = graph.neighbor_at(vertex, edge)
            if distances[destination] == -1:
                distances[destination] = distances[vertex] + 1
                parents[destination] = vertex
                order.append(destination)
    return BFSResult(distances^, parents^, order^)


@fieldwise_init
struct DFSResult(Copyable, Movable):
    """Owned complete DFS forest, including isolated vertices.

    parents[v] is -1 exactly for a forest root. roots lists roots in ascending
    ID order; discovery_order/finish_order are permutations of all vertex IDs.
    has_cycle detects a directed cycle, including self-loops. Parallel edges
    alone do not imply a cycle. Empty input gives empty lists and False.
    No references escape; copy/storage O(V+1), move O(1). Caller-owned fields
    can be edited; these invariants hold for the returned, unedited snapshot.
    """

    var parents: List[Int]
    var roots: List[Int]
    var discovery_order: List[Int]
    var finish_order: List[Int]
    var has_cycle: Bool


@fieldwise_init
struct _DFSFrame(Copyable, Movable):
    var vertex: Int
    var next_edge: Int


def depth_first_search[G: DirectedGraph](graph: G) raises -> DFSResult:
    """Borrow graph and return an iterative DFS forest, without recursion.

    Try roots in ascending ID order; examine each row in its stored order.
    Visit every vertex, even disconnected components. O(V+E+1) worst-case time,
    O(V+1) result and auxiliary storage with DirectedGraph access bounds.
    Empty input succeeds. Cycles are reported, not raised. Graph unchanged;
    allocation failure follows stdlib behavior.
    """
    var n = graph.vertex_count()
    var parents = List[Int](length=n, fill=-1)
    var roots = List[Int](capacity=n)
    var discovery = List[Int](capacity=n)
    var finish = List[Int](capacity=n)
    var color = List[UInt8](length=n, fill=0)
    var stack = List[_DFSFrame](capacity=n)
    var has_cycle = False
    for root in range(n):
        if color[root] != 0:
            continue
        roots.append(root)
        color[root] = 1
        discovery.append(root)
        stack.append(_DFSFrame(root, 0))
        while len(stack) != 0:
            var top = len(stack) - 1
            var vertex = stack[top].vertex
            var next_edge = stack[top].next_edge
            if next_edge == graph.out_degree(vertex):
                _ = stack.pop()
                color[vertex] = 2
                finish.append(vertex)
                continue
            # Advance before descending so the parent frame resumes correctly.
            stack[top].next_edge += 1
            var destination = graph.neighbor_at(vertex, next_edge)
            if color[destination] == 0:
                parents[destination] = vertex
                color[destination] = 1
                discovery.append(destination)
                stack.append(_DFSFrame(destination, 0))
            elif color[destination] == 1:
                has_cycle = True
    return DFSResult(parents^, roots^, discovery^, finish^, has_cycle)


def topological_order[G: DirectedGraph](graph: G) raises -> List[Int]:
    """Return owned reverse DFS finish order, or raise Error for any cycle.

    Empty graph returns an empty list. Every vertex occurs once and every edge
    points forward. Deterministic for fixed vertex/neighbor order, not promised
    lexicographically smallest. O(V+E+1) worst-case time and O(V+1) auxiliary/
    output storage. Graph unchanged; no partial result escapes on failure.
    """
    var traversal = depth_first_search(graph)
    if traversal.has_cycle:
        raise Error("topological order requires an acyclic directed graph")
    var n = len(traversal.finish_order)
    var result = List[Int](capacity=n)
    for i in range(n - 1, -1, -1):
        result.append(traversal.finish_order[i])
    return result^


def topological_sort[G: DirectedGraph](graph: G) raises -> List[Int]:
    """Order vertices so that every edge points forward, as in CLRS §20.4.

    The same as topological_order, including O(V+E+1) worst-case time,
    O(V+1) space, the deterministic result and the error for a cycle.
    """
    return topological_order(graph)
