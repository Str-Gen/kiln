"""Directed adjacency lists and immutable CSR; CLRS fourth edition §20.1.

Dense, fixed vertex IDs; parallel edges and self-loops retain insertion order.
See docs/graph-storage.md for invariants, ownership, and allocation bounds.
"""


from std.sys import size_of

# Keep element counts, doubled row capacities, and allocation bytes in Int.
comptime _MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
comptime _MAX_VERTICES = _MAX_INT // size_of[List[Int]]()
comptime _MAX_EDGES = _MAX_INT // (2 * size_of[Int]())


struct AdjacencyListGraph(Copyable, Movable):
    """Own a directed multigraph with fixed vertices and append-only edges.

    Storage and deep copy: O(V+E). Neighbor views immutably borrow this graph.
    Underscore fields are implementation details and must not be modified.
    """

    var _neighbors: List[List[Int]]
    var _edge_count: Int

    def __init__(out self, vertex_count: Int = 0) raises:
        """Create V isolated vertices in O(V) time/space.

        Reject negative V or unrepresentable buffer sizes before allocation.
        Allocation failure otherwise follows stdlib List behavior.
        """
        if vertex_count < 0:
            raise Error("vertex count must be nonnegative")
        if vertex_count > _MAX_VERTICES:
            raise Error("vertex storage is too large")
        self._neighbors = List[List[Int]](capacity=vertex_count)
        self._edge_count = 0
        for _ in range(vertex_count):
            self._neighbors.append(List[Int]())

    def vertex_count(self) -> Int:
        """Return the fixed vertex count (zero for empty) in O(1)."""
        return len(self._neighbors)

    def edge_count(self) -> Int:
        """Return inserted edge count, including duplicates/loops, in O(1)."""
        return self._edge_count

    def _check_vertex(self, vertex: Int) raises:
        if vertex < 0 or vertex >= self.vertex_count():
            raise Error("vertex ID out of range")

    def add_edge(mut self, source: Int, destination: Int) raises:
        """Append source -> destination in amortized O(1).

        Both IDs must lie in [0,V); validate before mutation. Empty graphs
        reject all edges. Loops/duplicates each add one edge. Growth can copy
        O(outdegree(source)) cells. Reject unrepresentable growth before
        mutation; allocation failure follows stdlib List. No neighbor borrow
        may remain in use across this operation, even for another source.
        """
        self._check_vertex(source)
        self._check_vertex(destination)
        if self._edge_count == _MAX_EDGES:
            raise Error("edge storage is too large")
        self._neighbors[source].append(destination)
        self._edge_count += 1

    def neighbors(
        self, vertex: Int
    ) raises -> Span[Int, origin_of(self._neighbors[0])]:
        """Borrow outgoing IDs in insertion order in O(1), without allocation.

        Require 0 <= vertex < V; isolated vertices yield an empty span.
        The read-only span cannot outlive self or overlap subsequent mutation
        while still in use. Traversal takes O(outdegree(vertex)).
        """
        self._check_vertex(vertex)
        # The return type names an interior origin; [0] is not evaluated.
        return Span(self._neighbors[vertex])

    def to_csr(self) -> CSRGraph:
        """Own an independent ordered snapshot in O(V+E) time/space.

        Does not mutate self; empty input produces offsets [0]. Previously
        returned snapshots remain unchanged by subsequent edge insertion.
        """
        return CSRGraph(self)


struct CSRGraph(Copyable, Movable):
    """Immutable directed snapshot with O(V+E) storage and deep copy.

    Offsets have length V+1, begin at zero, are monotone, and end at E.
    Destinations are valid vertex IDs. Only read-only views escape; underscore
    fields are implementation details and must not be modified.
    """

    var _offsets: List[Int]
    var _destinations: List[Int]

    def __init__(out self, graph: AdjacencyListGraph):
        """Copy graph in O(V+E); preserve per-source order and multiplicity.

        Own two buffers; borrow graph only during construction. Empty graphs
        produce a single zero offset and no destinations.
        """
        self._offsets = List[Int](capacity=graph.vertex_count() + 1)
        self._destinations = List[Int](capacity=graph.edge_count())
        self._offsets.append(0)
        for vertex in range(graph.vertex_count()):
            for destination in graph._neighbors[vertex]:
                self._destinations.append(destination)
            self._offsets.append(len(self._destinations))

    def vertex_count(self) -> Int:
        """Return the fixed vertex count, including zero, in O(1)."""
        return len(self._offsets) - 1

    def edge_count(self) -> Int:
        """Return edge count, including duplicates/loops, in O(1)."""
        return len(self._destinations)

    def neighbors(
        self, vertex: Int
    ) raises -> Span[Int, origin_of(self._destinations[0])]:
        """Borrow a read-only outgoing slice in O(1), with no allocation.

        Require 0 <= vertex < V; isolated vertices yield an empty span.
        Traversal takes O(outdegree(vertex)). The view cannot outlive self
        or remain in use across replacement/move of the owning snapshot.
        """
        if vertex < 0 or vertex >= self.vertex_count():
            raise Error("vertex ID out of range")
        return self._destinations[
            self._offsets[vertex] : self._offsets[vertex + 1]
        ]
