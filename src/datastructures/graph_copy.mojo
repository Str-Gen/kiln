"""Ordered CSR copies with both vertex maps and original edge positions."""

from std.collections import ImmSpan
from std.sys import size_of
from .property_map import ReadablePropertyMap
from .vertex_property import (
    ReadableVertexMap,
    _check_layout_width,
    _dense_gather,
)
from .graph import CSRGraph, DirectedGraph, _MAX_VERTICES, _MAX_EDGES


struct GraphCopy(Copyable, Movable):
    """Own a CSR and the correspondence to its source. See docs/graph-copy.md.

    Space and deep copy take O(1+V+e) for V original vertices and e
    copied arcs. All views expire on move, replacement or destruction.
    """

    var _graph: CSRGraph
    var _labels: List[Int]
    var _vertices: List[Int]
    var _positions: List[Int]
    var _original_edges: Int

    def __init__(out self) raises:
        """Create an independent empty result with no source in O(1)."""
        self._graph = CSRGraph(0, [])
        self._labels = List[Int]()
        self._vertices = List[Int]()
        self._positions = List[Int]()
        self._original_edges = 0

    def graph(self) -> ref[self._graph] CSRGraph:
        """Borrow the copied CSR, possibly empty, in O(1)."""
        return self._graph

    def labels(self) -> type_of(Span(self._labels)):
        """Borrow new IDs per old ID, with −1 for omissions, in O(1)."""
        return Span(self._labels)

    def vertices(self) -> type_of(Span(self._vertices)):
        """Borrow old IDs per new ID in O(1). Empty for no retained vertices."""
        return Span(self._vertices)

    def positions(self) -> type_of(Span(self._positions)):
        """Borrow old source-major IDs in copied arc order in O(1)."""
        return Span(self._positions)

    def original_edge_count(self) -> Int:
        """Read the original arc count including omitted arcs in O(1)."""
        return self._original_edges

    def original_position(self, vertex: Int, index: Int) raises -> Int:
        """Map a copied row and local index in O(1). Reject invalid indices."""
        if index < 0 or index >= self._graph.out_degree(vertex):
            raise Error("copied arc index out of bounds")
        return self._positions[self._graph._offsets[vertex] + index]

    def vertex_properties[
        T: Copyable & Deinitable, //, width: Int = 1
    ](self, values: ImmSpan[T, _]) raises -> List[T]:
        """Copy dense values into new vertex order, empty if none survive.

        Require one value per original vertex. No mutations or escaping
        borrows. O(1+k) work and output for k copies. Widths 1, 2, 4, 8
        or 16 group Int loads. Other types use scalar copies.
        """
        return _transport[width](values, len(self._labels), self.vertices())

    def edge_properties[
        T: Copyable & Deinitable, //, width: Int = 1
    ](self, values: ImmSpan[T, _]) raises -> List[T]:
        """Copy dense values into new flat arc order, empty if no arcs.

        Require one value per original flat arc. Same bounds, width
        choices and ownership as vertex_properties.
        """
        return _transport[width](values, self._original_edges, self.positions())

    def read_properties[
        V: ReadableVertexMap, E: ReadablePropertyMap
    ](self, vertices: V, edges: E) raises -> Tuple[
        List[Optional[V.Value]], List[Optional[E.Value]]
    ]:
        """Read vertices then arcs into two owned lists, preserving holes.

        Match the original vertex domain and use Int edge keys. No input
        changes or escaping borrows. Read each retained ID exactly once,
        stopping on error. O(1+k) work and storage plus k accesses, none
        on empty. See docs/graph-copy.md for order and failure behavior.
        """
        comptime assert E.Key == Int, "edge property keys must be Int"
        if len(vertices) != len(self._labels):
            raise Error("wrong vertex property domain")
        var n = len(self._vertices)
        var m = len(self._positions)
        _check_output[Optional[V.Value]](n)
        _check_output[Optional[E.Value]](m)
        var rows = List[Optional[V.Value]](capacity=n)
        var arcs = List[Optional[E.Value]](capacity=m)
        for u in self._vertices:
            rows.append(vertices.get(u))
        for p in self._positions:
            arcs.append(edges.get(rebind[E.Key](p)))
        return (rows^, arcs^)

    def _pack[
        G: DirectedGraph, //, induced: Bool = False, discover: Bool = False
    ](mut self, source: G) raises:
        comptime assert not (induced and discover)
        var n = len(self._labels)
        var starts = List[Int](capacity=n + 1)
        starts.append(0)
        for u in range(n):
            var degree = source.out_degree(u)
            if degree < 0 or degree > _MAX_EDGES - self._original_edges:
                raise Error("invalid graph copy edge count")
            self._original_edges += degree
            starts.append(self._original_edges)

        self._graph._offsets.reserve(len(self._vertices) + 1)
        # A tiny selection may omit a very large number of arcs.
        if len(self._vertices) == n:
            self._graph._destinations.reserve(self._original_edges)
            self._positions.reserve(self._original_edges)
        # For a reachable copy, new-to-old IDs double as the FIFO.
        var head = 0
        while head < len(self._vertices):
            var u = self._vertices[head]
            head += 1
            var base = starts[u]
            for i in range(starts[u + 1] - base):
                var v = source.neighbor_at(u, i)
                if v < 0 or v >= n:
                    raise Error("graph copy endpoint outside graph")
                var label = self._labels[v]
                comptime if induced:
                    if label < 0:
                        continue
                elif discover:
                    if label < 0:
                        label = len(self._vertices)
                        self._labels[v] = label
                        self._vertices.append(v)
                self._graph._destinations.append(label)
                self._positions.append(base + i)
            self._graph._offsets.append(len(self._positions))


def _check_output[T: Deinitable](n: Int) raises:
    if n > Int.max // max(1, size_of[T]()):
        raise Error("property result too large")


def _transport[
    T: Copyable & Deinitable, //, width: Int
](
    values: ImmSpan[T, _], expected: Int, indices: ImmSpan[Int, _]
) raises -> List[T]:
    _check_layout_width[width]()
    if len(values) != expected:
        raise Error("incorrect graph property count")
    _check_output[T](len(indices))
    comptime if T == Int and width > 1:
        return rebind_var[List[T]](
            _dense_gather[width](
                rebind[ImmSpan[Int, origin_of(values[0])]](values), indices
            )
        )
    else:
        var result = List[T](capacity=len(indices))
        for i in indices:
            result.append(values[i].copy())
        return result^


def _inverse(n: Int, ids: ImmSpan[Int, _]) raises -> List[Int]:
    var inverse = List[Int](length=n, fill=-1)
    for i in range(len(ids)):
        var v = ids[i]
        if v < 0 or v >= n or inverse[v] >= 0:
            raise Error("invalid or duplicate graph copy ID")
        inverse[v] = i
    return inverse^


def relabel_graph[
    G: DirectedGraph
](graph: G, labels: ImmSpan[Int, _]) raises -> GraphCopy:
    """Copy all rows with the given permutation from old IDs to new.

    Require stable graph access. Reject invalid sizes, labels and
    endpoints. Empty inputs give an empty result. Borrow both inputs
    only during the call. O(1+V+E) worst-case work and result storage,
    O(1+V) scratch. Preserve parallel edges, loops and row order.
    """
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES or len(labels) != n:
        raise Error("relabeling requires one label per vertex")
    var result = GraphCopy()
    result._vertices = _inverse(n, labels)
    result._labels.extend(labels)
    result._pack(graph)
    return result^


def induced_graph[
    G: DirectedGraph
](graph: G, vertices: ImmSpan[Int, _]) raises -> GraphCopy:
    """Copy the induced subgraph in the order of distinct selected IDs.

    Reject invalid selections or sizes. Require stable access to degrees
    and selected rows. Empty selection gives no vertices. No changes or
    escaping borrows. O(1+V+D) work for D arcs leaving selected rows,
    O(1+V+e) peak space for e retained arcs. See docs/graph-copy.md.
    """
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES or len(vertices) > n:
        raise Error("invalid graph selection size")
    var result = GraphCopy()
    result._labels = _inverse(n, vertices)
    result._vertices.extend(vertices)
    result._pack[induced=True](graph)
    return result^


def reachable_graph[
    G: DirectedGraph
](graph: G, source: Int) raises -> GraphCopy:
    """Copy reachable rows in BFS order, starting with source as zero.

    Reject invalid sizes and sources, including all sources on empty.
    Require stable access to degrees and reached rows. No changes or
    escaping borrows. O(1+V+e) worst-case work and space for e reached
    arcs. Preserve every arc, including non-tree arcs and duplicates.
    """
    var n = graph.vertex_count()
    if n > _MAX_VERTICES or source < 0 or source >= n:
        raise Error("invalid graph copy source or size")
    var result = GraphCopy()
    result._labels = List[Int](length=n, fill=-1)
    result._labels[source] = 0
    result._vertices.append(source)
    result._pack[discover=True](graph)
    return result^
