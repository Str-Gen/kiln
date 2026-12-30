"""Streaming DOT output. See docs/graphviz.md."""

from std.sys import simd_width_of
from ._lane_search import _find_lane
from .stable_partition import LanePredicate
from .text_fields import _write_quoted
from .graph import DirectedGraph
from .simple_undirected_graph import SimpleUndirectedGraph


def write_graphviz_nodes(mut writer: Some[Writer], vertex_count: Int) raises:
    """Append dense DOT node statements in order, including isolates.

    Zero does nothing. Negative counts raise before output. O(1+B)
    work for B bytes, O(1) scratch beyond the writer. No retained borrows.
    """
    if vertex_count < 0:
        raise Error("negative vertex count")
    for v in range(vertex_count):
        writer.write(v, ";\n")


def _vertex_count[
    G: AnyType
](graph: G) -> Int where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    comptime if conforms_to(G, DirectedGraph):
        return graph.vertex_count()
    else:
        return rebind[SimpleUndirectedGraph](graph).vertex_count()


def _visit_edges[
    G: AnyType
](graph: G, visit: Some[def(Int, Int) raises]) raises where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    comptime if conforms_to(G, DirectedGraph):
        for u in range(graph.vertex_count()):
            for i in range(graph.out_degree(u)):
                visit(u, graph.neighbor_at(u, i))
    else:
        ref simple = rebind[SimpleUndirectedGraph](graph)
        for u in range(simple.vertex_count()):
            for v in simple.neighbors(u):
                if u < v:
                    visit(u, v)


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

    def emit(u: Int, v: Int) {mut writer}:
        comptime if conforms_to(G, DirectedGraph):
            writer.write(u, "->", v, " ;\n")
        else:
            writer.write(u, "--", v, " ;\n")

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
    comptime if conforms_to(G, DirectedGraph):
        writer.write("digraph G {\n")
    else:
        writer.write("graph G {\n")
    write_graphviz_nodes(writer, _vertex_count(graph))
    write_graphviz_edges(writer, graph)
    writer.write("}\n")


@fieldwise_init
struct _Control(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return (x.lt(32) & x.ne(9) & x.ne(10)) | x.eq(127)


def write_graphviz_label[
    width: Int = min(64, simd_width_of[UInt8]())
](mut writer: Some[Writer], text: StringSpan) raises:
    """Append a quoted literal label. Empty writes two double quotes.

    Escape double quotes, backslashes and LF. Keep HT, reject other
    ASCII controls before writing. No retained borrows. O(1+bytes)
    work for fixed width, O(width) scratch excluding the writer.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid DOT scan width"
    var bytes = text.as_bytes()
    if _find_lane[width, True, False, False](bytes, _Control()) < len(bytes):
        raise Error("unsupported ASCII control in Graphviz label")
    _write_quoted[width, True](writer, text)
