"""Directed adjacency lists and immutable CSR; CLRS fourth edition §20.1.

Dense, fixed vertex IDs; parallel edges and self-loops retain insertion order.
See docs/graph-storage.md for invariants, ownership, and allocation bounds.
"""


from std.sys import size_of

# Keep element counts, doubled row capacities, and allocation bytes in Int.
comptime _MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
comptime _MAX_VERTICES = _MAX_INT // size_of[List[Int]]()
comptime _MAX_EDGES = _MAX_INT // (2 * size_of[Int]())


trait DirectedGraph:
    """Read-only dense-ID directed graph interface for traversal.

    vertex_count is nonnegative; neighbor_at yields valid IDs in [0,V), in a
    stable order. Built-in implementations provide O(1) count/index access.
    Custom implementations must uphold these laws and bounds for the traversal
    guarantees to apply. Queries must not mutate the graph.
    """

    def vertex_count(self) -> Int:
        """Return the fixed nonnegative vertex count in O(1)."""
        ...

    def out_degree(self, vertex: Int) raises -> Int:
        """Return outgoing count in O(1); invalid vertex IDs raise."""
        ...

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        """Read outgoing ID at index in O(1); invalid vertex/index raises.

        Require index in [0,out_degree(vertex)); isolated rows reject all indices.
        """
        ...


struct AdjacencyListGraph(Copyable, DirectedGraph, Movable):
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

    def has_edge(self, source: Int, destination: Int) raises -> Bool:
        """Test for at least one edge source -> destination.

        Both IDs must lie in [0,V), else raise. Scan the source row in
        O(1+outdegree(source)) worst-case time without allocation.
        """
        self._check_vertex(source)
        self._check_vertex(destination)
        return destination in self._neighbors[source]

    def out_degree(self, vertex: Int) raises -> Int:
        """Return outgoing count in O(1); invalid vertex raises, isolated is zero.
        """
        return len(self.neighbors(vertex))

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        """Return outgoing ID at index in O(1), without mutation or allocation.

        Require valid vertex and index in [0,out_degree(vertex)); otherwise
        raise Error. Empty/isolated rows reject every index. No reference escapes.
        """
        var row = self.neighbors(vertex)
        if index < 0 or index >= len(row):
            raise Error("neighbor index out of range")
        return row[index]

    def neighbors(
        self, vertex: Int
    ) raises -> type_of(Span(self._neighbors[0])):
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


struct CSRGraph(Copyable, DirectedGraph, Movable):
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

    def __init__(
        out self, vertex_count: Int, arcs: List[Tuple[Int, Int]]
    ) raises:
        """Pack borrowed (source, destination) pairs in stable row order.

        Require representable sizes and IDs in [0,V) before allocating.
        An empty log gives V isolates. Own an independent snapshot in
        O(V+E+1) worst-case time and space, O(1) scratch. See
        docs/blue1/csr_arcs.md.
        """
        if vertex_count < 0 or vertex_count > _MAX_VERTICES:
            raise Error("invalid CSR vertex count")
        if len(arcs) > _MAX_EDGES:
            raise Error("CSR edge storage is too large")
        for arc in arcs:
            if (
                arc[0] < 0
                or arc[0] >= vertex_count
                or arc[1] < 0
                or arc[1] >= vertex_count
            ):
                raise Error("CSR endpoint outside graph")

        self._offsets = List[Int](length=vertex_count + 1, fill=0)
        self._destinations = List[Int](length=len(arcs), fill=0)
        for arc in arcs:
            self._offsets[arc[0]] += 1
        self._row_ends()
        # Fill backwards from exclusive row ends. Cursors finish at
        # row starts, leaving the sentinel at E even for an empty row.
        for i in range(len(arcs) - 1, -1, -1):
            var source = arcs[i][0]
            self._offsets[source] -= 1
            self._destinations[self._offsets[source]] = arcs[i][1]

    def _row_ends(mut self):
        # Initially out-degrees followed by a zero sentinel.
        for i in range(1, len(self._offsets)):
            self._offsets[i] += self._offsets[i - 1]

    def vertex_count(self) -> Int:
        """Return the fixed vertex count, including zero, in O(1)."""
        return len(self._offsets) - 1

    def edge_count(self) -> Int:
        """Return edge count, including duplicates/loops, in O(1)."""
        return len(self._destinations)

    def out_degree(self, vertex: Int) raises -> Int:
        """Return outgoing count in O(1); invalid vertex raises, isolated is zero.
        """
        return len(self.neighbors(vertex))

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        """Return outgoing ID at index in O(1), without mutation or allocation.

        Require valid vertex and index in [0,out_degree(vertex)); otherwise
        raise Error. Empty/isolated rows reject every index. No reference escapes.
        """
        var row = self.neighbors(vertex)
        if index < 0 or index >= len(row):
            raise Error("neighbor index out of range")
        return row[index]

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
