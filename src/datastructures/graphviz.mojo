"""Streaming DOT output. See docs/graphviz.md."""

from std.sys import simd_width_of
from ._lane_search import _find_lane
from .stable_partition import LanePredicate
from .text_fields import _write_quoted
from .graph import DirectedGraph
from .simple_undirected_graph import SimpleUndirectedGraph
from .graph_output import GraphOutputEdge, _vertex_count, _visit_edges


comptime _WIDTH = min(64, simd_width_of[UInt8]())


@fieldwise_init
struct _Control(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return (x.lt(32) & x.ne(9) & x.ne(10)) | x.eq(127)


def write_graphviz_label[
    width: Int = _WIDTH
](mut writer: Some[Writer], text: StringSpan) raises:
    """Append a quoted literal label. Empty writes two double quotes.

    Escape double quotes, backslashes and LF. Keep HT, reject other
    ASCII controls before writing. No retained borrows. O(1+bytes)
    work for fixed width, O(width) scratch excluding the writer.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid DOT scan width"
    _check_label[width](text)
    _write_quoted[width, True](writer, text)


def _check_label[width: Int](text: StringSpan) raises:
    var bytes = text.as_bytes()
    if _find_lane[width, True, False, False](bytes, _Control()) < len(bytes):
        raise Error("unsupported ASCII control in Graphviz label")


def _keyword(name: StringSpan) -> Bool:
    if name.byte_length() < 4 or name.byte_length() > 8:
        return False
    var first = name.as_bytes()[0] | 32
    if (
        first != 100
        and first != 101
        and first != 103
        and first != 110
        and first != 115
    ):
        return False
    var s = name.lower()
    return (
        s == "node"
        or s == "edge"
        or s == "graph"
        or s == "digraph"
        or s == "strict"
        or s == "subgraph"
    )


struct GraphvizAttributes(Movable, Writable):
    """An ordered, owning list of literal DOT assignments for one statement."""

    var _text: String

    def __init__(out self):
        """Start empty in O(1)."""
        self._text = String()

    def add(mut self, name: StringSpan, value: StringSpan) raises:
        """Append a literal attribute. Repeated names keep insertion order.

        Require ASCII identifier names. Reject invalid names or label
        controls before mutation. Empty values are valid. No retained
        borrows. Amortized linear work and space in input bytes.
        """
        var raw = name.as_bytes()
        if not len(raw):
            raise Error("empty DOT attribute name")
        for i in range(len(raw)):
            var c = raw[i]
            var letter = c | 32
            if (
                c != 95
                and not (97 <= letter <= 122)
                and not (i and 48 <= c <= 57)
            ):
                raise Error("invalid DOT attribute name")
        _check_label[_WIDTH](value)
        if self._text.byte_length():
            self._text.write(", ")
        if _keyword(name):
            self._text.write('"', name, '"=')
        else:
            self._text.write(name, "=")
        _write_quoted[_WIDTH, True](self._text, value)

    def write_to(self, mut writer: Some[Writer]):
        """Append bracketed assignments or nothing if empty. O(1+bytes)."""
        if self._text.byte_length():
            writer.write("[", self._text, "]")


trait GraphvizProperties:
    """Populate one scratch list at a time. Never retain it or edit the graph.

    Each method defaults to no output. Failures propagate before the
    corresponding statement is written. Earlier effects remain visible.
    """

    def graph(mut self, mut attrs: GraphvizAttributes) raises:
        """Run once after the header, even for empty graphs."""
        pass

    def node(mut self, vertex: Int, mut attrs: GraphvizAttributes) raises:
        """Run once per vertex in order, including isolates."""
        pass

    def edge(
        mut self, edge: GraphOutputEdge, mut attrs: GraphvizAttributes
    ) raises:
        """Run once per emitted edge, including parallel copies."""
        pass


@fieldwise_init
struct _Plain(GraphvizProperties):
    pass


def write_graphviz_nodes(mut writer: Some[Writer], vertex_count: Int) raises:
    """Append dense DOT node statements in order, including isolates.

    Zero does nothing. Negative counts raise before output. O(1+B)
    work for B bytes, O(1) scratch beyond the writer. No retained borrows.
    """
    var properties = _Plain()
    _nodes(writer, vertex_count, properties)


def _nodes(
    mut writer: Some[Writer],
    vertex_count: Int,
    mut properties: Some[GraphvizProperties],
) raises:
    if vertex_count < 0:
        raise Error("negative vertex count")
    var attrs = GraphvizAttributes()
    for v in range(vertex_count):
        properties.node(v, attrs)
        writer.write(v, attrs, ";\n")
        attrs._text.resize(0)


def write_graphviz_edges[
    G: AnyType
](mut writer: Some[Writer], graph: G) raises where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    """Append DOT edge statements in source and row order. No header.

    Preserve directed loops and multiplicity. Emit simple undirected
    pairs once. No bytes for zero edges. A query error leaves a prefix.
    O(1+V+E+B) work for B bytes, O(1) scratch. No retained borrows.
    """

    var properties = _Plain()
    _edges(writer, graph, properties)


def _edges[
    G: AnyType
](
    mut writer: Some[Writer], graph: G, mut properties: Some[GraphvizProperties]
) raises where (conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph):
    var attrs = GraphvizAttributes()

    def emit(e: GraphOutputEdge) raises {mut writer, mut properties, mut attrs}:
        properties.edge(e, attrs)
        comptime if conforms_to(G, DirectedGraph):
            writer.write(e.source, "->", e.target, " ", attrs, ";\n")
        else:
            writer.write(e.source, "--", e.target, " ", attrs, ";\n")
        attrs._text.resize(0)

    _visit_edges(graph, emit)


def write_graphviz[
    G: AnyType
](mut writer: Some[Writer], graph: G) raises where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    """Append a DOT document, including the header and footer even if empty.

    Borrow the graph in stable row order. A query error leaves a prefix.
    O(1+V+E+B) work for B bytes, O(1) scratch beyond the writer.
    """
    var properties = _Plain()
    write_graphviz(writer, graph, properties)


def write_graphviz[
    G: AnyType
](
    mut writer: Some[Writer], graph: G, mut properties: Some[GraphvizProperties]
) raises where (conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph):
    """Append DOT with ordered graph, node and edge callbacks.

    An empty graph still gets its graph callback. A failed statement
    writes nothing. Keep earlier output and callback effects.
    O(1+V+E+B) work for B bytes plus policy costs. O(1+M) scratch
    for the largest attribute list. No retained borrows.
    """
    comptime if conforms_to(G, DirectedGraph):
        writer.write("digraph G {\n")
    else:
        writer.write("graph G {\n")
    var attrs = GraphvizAttributes()
    properties.graph(attrs)
    if attrs._text.byte_length():
        writer.write("graph ", attrs, ";\n")
    _nodes(writer, _vertex_count(graph), properties)
    _edges(writer, graph, properties)
    writer.write("}\n")
