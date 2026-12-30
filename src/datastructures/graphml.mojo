"""Typed GraphML output. See docs/graphml.md."""
from std.bit import count_trailing_zeros
from std.math import isfinite
from std.memory import ArcPointer
from std.sys import simd_width_of
from ._lane_mask import _lane_mask
from ._lane_search import _find_lane
from .stable_partition import LanePredicate
from .graph import DirectedGraph
from .graph_output import GraphOutputEdge, _vertex_count, _visit_edges
from .simple_undirected_graph import SimpleUndirectedGraph


def _check_xml(text: StringSpan) raises:
    for cp in text.codepoints():
        var c = Int(cp)
        if (
            c == 0xFFFE
            or c == 0xFFFF
            or (c < 32 and c != 9 and c != 10 and c != 13)
        ):
            raise Error("invalid GraphML character")


@fieldwise_init
struct _PossibleControl(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        # In a valid UTF-8 span both excluded non-ASCII scalars start
        # with EF. Scalar validation distinguishes them from legal text.
        return (x.lt(32) & x.ne(9) & x.ne(10) & x.ne(13)) | x.eq(0xEF)


@inline(.always)
def _entity[
    attribute: Bool
](
    mut writer: Some[Writer], text: StringSpan, start: Int, i: Int, c: UInt8
) -> Int:
    if c == 38:
        writer.write(text[byte=start:i], "&amp;")
    elif c == 60:
        writer.write(text[byte=start:i], "&lt;")
    elif c == 62:
        writer.write(text[byte=start:i], "&gt;")
    elif c == 34:
        writer.write(text[byte=start:i], "&quot;")
    elif c == 39:
        writer.write(text[byte=start:i], "&apos;")
    elif c == 13:
        writer.write(text[byte=start:i], "&#13;")
    elif attribute and c == 9:
        writer.write(text[byte=start:i], "&#9;")
    elif attribute and c == 10:
        writer.write(text[byte=start:i], "&#10;")
    else:
        return start
    return i + 1


def _xml[
    attribute: Bool, width: Int = 1
](mut writer: Some[Writer], text: StringSpan):
    # Prevalidated UTF-8. Only cut next to single-byte ASCII characters.
    var raw = text.as_bytes()
    var start = 0
    var i = 0
    comptime if width > 1:
        var src = raw.unsafe_ptr()
        while i <= len(raw) - width:
            # SAFETY: the entire group fits. UInt8 needs only byte alignment.
            var x = src.unsafe_load[width=width](i)
            var hit = (
                x.eq(38) | x.eq(60) | x.eq(62) | x.eq(34) | x.eq(39) | x.eq(13)
            )
            comptime if attribute:
                hit |= x.eq(9) | x.eq(10)
            var bits = _lane_mask(hit)
            while bits:
                var pos = i + Int(count_trailing_zeros(bits))
                start = _entity[attribute](writer, text, start, pos, raw[pos])
                bits &= bits - 1
            i += width
    while i < len(raw):
        start = _entity[attribute](writer, text, start, i, raw[i])
        i += 1
    writer.write(text[byte=start:])


enum GraphMLScope(Equatable, ImplicitlyCopyable, Writable):
    """The kind of record that can carry a declared property."""

    case graph
    case node
    case edge


def _domain(scope: GraphMLScope) -> String:
    if scope == GraphMLScope.node:
        return "node"
    if scope == GraphMLScope.edge:
        return "edge"
    return "graph"


def _type_name[T: AnyType]() -> String:
    comptime if T == String:
        return "string"
    elif T == Bool:
        return "boolean"
    elif T == Int32:
        return "int"
    elif T == Int64 or T == Int:
        return "long"
    elif T == Float32:
        return "float"
    elif T == Float64:
        return "double"
    else:
        comptime assert False, "unsupported GraphML key type"


@fieldwise_init
struct GraphMLKey[T: AnyType](Copyable, Movable):
    """Typed key. Copies retain the namespace token in O(1), even after a move.
    """

    var _owner: ArcPointer[UInt8]
    var _index: Int
    var _scope: GraphMLScope

    def id(self) -> Int:
        """Return the immutable zero-based declaration index in O(1)."""
        return self._index

    def scope(self) -> GraphMLScope:
        """Return the declared property domain in O(1)."""
        return self._scope


struct GraphMLSchema(Movable, Sized, Writable):
    """Append-only key declarations with distinct scopes and stable IDs."""

    var _owner: ArcPointer[UInt8]
    var _fields: Dict[Tuple[String, String], String]

    def __init__(out self):
        """Start empty with a fresh identity in O(1)."""
        self._owner = ArcPointer(UInt8(0))
        self._fields = Dict[Tuple[String, String], String]()

    def __len__(self) -> Int:
        """Return the number of registered keys in O(1)."""
        return len(self._fields)

    def add[
        T: AnyType
    ](mut self, scope: GraphMLScope, var name: String) raises -> GraphMLKey[T]:
        """Consume a nonempty XML-compatible name. Return a new typed key.

        A duplicate scoped name or invalid text raises without insertion.
        Existing keys remain valid. Expected amortized O(1) table work
        plus text validation, comparison and hashing costs.
        """
        if not name.byte_length():
            raise Error("empty GraphML attribute name")
        _check_xml(name)
        var key = (_domain(scope), name^)
        if key in self._fields:
            raise Error("duplicate GraphML attribute name")
        var index = len(self)
        self._fields[key^] = _type_name[T]()
        return GraphMLKey[T](self._owner, index, scope)

    def write_to(self, mut writer: Some[Writer]):
        """Append declarations in O(1+output bytes). Empty emits nothing."""
        var index = 0
        for item in self._fields.items():
            writer.write(
                '  <key id="key', index, '" for="', item.key[0], '" attr.name="'
            )
            _xml[True](writer, item.key[1])
            writer.write('" attr.type="', item.value, '" />\n')
            index += 1


def _text_content[width: Int](mut out: String, text: StringSpan):
    # Preserve an all-space field even for readers that trim whitespace.
    var raw = text.as_bytes()
    for c in raw:
        if c != 32:
            _xml[False, width](out, text)
            return
    if len(raw):
        out.write("&#32;", text[byte=1:])


struct GraphMLData(Movable, Sized):
    """Reusable owned fields for one scope and one schema snapshot."""

    var _owner: ArcPointer[UInt8]
    var _scope: GraphMLScope
    var _seen: List[Bool]
    var _used: List[Int]
    var _body: String

    def __init__(out self, schema: GraphMLSchema, scope: GraphMLScope):
        """Start empty. Snapshot identity and key count in O(1+keys) space and time.
        """
        self._owner = schema._owner
        self._scope = scope
        self._seen = List[Bool](length=len(schema), fill=False)
        self._used = List[Int]()
        self._body = String()

    def __len__(self) -> Int:
        """Return the number of present fields in O(1)."""
        return len(self._used)

    def clear(mut self):
        """Forget fields in O(1+fields). Retain scope, schema and storage."""
        for i in self._used:
            self._seen[i] = False
        self._used.clear()
        self._body.resize(0)

    def _index[T: AnyType](self, key: GraphMLKey[T]) raises -> Int:
        var i = key.id()
        if (
            not (key._owner is self._owner)
            or key.scope() != self._scope
            or i < 0
            or i >= len(self._seen)
        ):
            raise Error("GraphML key outside this record")
        if self._seen[i]:
            raise Error("duplicate GraphML data")
        return i

    def _start(mut self, i: Int):
        self._seen[i] = True
        self._used.append(i)
        if self._scope == GraphMLScope.graph:
            self._body.write("   ")
        else:
            self._body.write("      ")
        self._body.write('<data key="key', i, '">')

    def add_text[
        width: Int = min(64, simd_width_of[UInt8]())
    ](mut self, key: GraphMLKey[String], text: StringSpan) raises:
        """Serialize a borrowed text span with the same checks as add.

        Empty values are present. No retained borrow. Amortized linear
        work and space in 1+bytes for fixed width, O(width) scratch.
        """
        comptime assert width in (
            1,
            2,
            4,
            8,
            16,
            32,
            64,
        ), "invalid XML scan width"
        var i = self._index(key)
        comptime if width == 1:
            _check_xml(text)
        else:
            var raw = text.as_bytes()
            if _find_lane[width, True, False, False](
                raw, _PossibleControl()
            ) < len(raw):
                _check_xml(text)
        self._start(i)
        _text_content[width](self._body, text)
        self._body.write("</data>\n")

    def add[T: Writable](mut self, key: GraphMLKey[T], value: T) raises:
        """Borrow and serialize a typed property in call order.

        Foreign, late, wrong-scope or duplicate keys, invalid XML and
        nonfinite numbers raise without adding anything. Empty strings
        are present. Amortized O(1+encoded bytes) work and storage.
        """
        comptime if T == String:
            self.add_text(
                rebind[GraphMLKey[String]](key), rebind[String](value)
            )
        else:
            var i = self._index(key)
            comptime if T == Float32:
                if not isfinite(rebind[Float32](value)):
                    raise Error("nonfinite GraphML float")
            elif T == Float64:
                if not isfinite(rebind[Float64](value)):
                    raise Error("nonfinite GraphML double")
            self._start(i)
            comptime if T == Bool:
                self._body.write(Int(rebind[Bool](value)))
            else:
                self._body.write(value)
            self._body.write("</data>\n")


def _node(mut writer: Some[Writer], vertex: Int, body: StringSpan) raises:
    if vertex < 0:
        raise Error("negative GraphML vertex")
    writer.write('    <node id="n', vertex, '">\n', body, "    </node>\n")


def write_graphml_node(mut writer: Some[Writer], vertex: Int) raises:
    """Append a bare node in O(1) work. Negative IDs raise before writing."""
    _node(writer, vertex, "")


def write_graphml_node(
    mut writer: Some[Writer], vertex: Int, data: GraphMLData
) raises:
    """Append one node with borrowed fields in O(1+output bytes) time.

    Wrong scope or negative ID raises before writing. Empty data is
    valid. Constant scratch excluding the destination. Retain no borrow.
    """
    if data._scope != GraphMLScope.node:
        raise Error("GraphML node data required")
    _node(writer, vertex, data._body)


def _check_edge(vertices: Int, edge: GraphOutputEdge) raises:
    if (
        vertices < 0
        or edge.edge_id < 0
        or edge.source < 0
        or edge.source >= vertices
        or edge.target < 0
        or edge.target >= vertices
    ):
        raise Error("invalid GraphML edge or vertex ID")


def _edge(mut writer: Some[Writer], edge: GraphOutputEdge, body: StringSpan):
    writer.write(
        '    <edge id="e',
        edge.edge_id,
        '" source="n',
        edge.source,
        '" target="n',
        edge.target,
        '">\n',
        body,
        "    </edge>\n",
    )


def write_graphml_edge(
    mut writer: Some[Writer], vertices: Int, edge: GraphOutputEdge
) raises:
    """Append a bare edge in O(1). Reject negative IDs and missing endpoints.

    An empty graph has no valid endpoint. Fail before writing anything.
    """
    _check_edge(vertices, edge)
    _edge(writer, edge, "")


def write_graphml_edge(
    mut writer: Some[Writer],
    vertices: Int,
    edge: GraphOutputEdge,
    data: GraphMLData,
) raises:
    """Append one edge, borrowing fields only for this call.

    Reject wrong scope, negative IDs or absent endpoints before writing.
    No endpoint is valid in an empty graph. O(1+output bytes) time and
    O(1) scratch. The caller ensures ID uniqueness across records.
    """
    if data._scope != GraphMLScope.edge:
        raise Error("GraphML edge data required")
    _check_edge(vertices, edge)
    _edge(writer, edge, data._body)


trait GraphMLProperties:
    """Ordered callbacks. Add fields to the empty scratch record.

    Do not replace or retain the record. Each default omits all data.
    A throwing callback stops output before its record is emitted.
    """

    def graph(mut self, mut data: GraphMLData) raises:
        """Run once, including on an empty graph."""
        pass

    def node(mut self, vertex: Int, mut data: GraphMLData) raises:
        """Run once per vertex in ID order."""
        pass

    def edge(mut self, edge: GraphOutputEdge, mut data: GraphMLData) raises:
        """Run once per emitted edge, including parallel copies."""
        pass


@fieldwise_init
struct _Plain(GraphMLProperties):
    pass


def _check_data(
    data: GraphMLData, schema: GraphMLSchema, scope: GraphMLScope
) raises:
    if (
        data._scope != scope
        or not (data._owner is schema._owner)
        or len(data._seen) != len(schema)
    ):
        raise Error("GraphML callback replaced the record context")


def write_graphml[
    G: AnyType
](mut writer: Some[Writer], graph: G) raises where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    """Append a plain UTF-8 GraphML document, even for an empty graph.

    Borrow the stable graph for this call. Query errors leave a prefix.
    O(1+V+E+B) work for B output bytes. O(1) scratch beyond the writer.
    """
    var policy = _Plain()
    write_graphml(writer, graph, GraphMLSchema(), policy)


def write_graphml[
    G: AnyType
](
    mut writer: Some[Writer],
    graph: G,
    schema: GraphMLSchema,
    mut policy: Some[GraphMLProperties],
) raises where (conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph):
    """Append one GraphML document with typed graph, node and edge data.

    Borrow a stable graph and schema. Invoke graph even if empty.
    On error stop before the failed record. Earlier effects remain.
    O(1+keys+V+E+output bytes) work plus callbacks and destination
    costs. O(1+keys+largest data record) scratch. No retained borrows.
    """
    var n = _vertex_count(graph)
    if n < 0:
        raise Error("negative GraphML vertex count")
    writer.write(
        '<?xml version="1.0" encoding="UTF-8"?>\n',
        '<graphml xmlns="http://graphml.graphdrawing.org/xmlns" ',
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" ',
        'xsi:schemaLocation="http://graphml.graphdrawing.org/xmlns ',
        'http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd">\n',
        schema,
    )
    var data = GraphMLData(schema, GraphMLScope.graph)
    policy.graph(data)
    _check_data(data, schema, GraphMLScope.graph)
    writer.write('  <graph id="G" edgedefault="')
    comptime if conforms_to(G, DirectedGraph):
        writer.write("directed")
    else:
        writer.write("undirected")
    writer.write(
        (
            '" parse.nodeids="canonical" parse.edgeids="canonical"'
            ' parse.order="nodesfirst">\n'
        ),
        data._body,
    )
    data._scope = GraphMLScope.node
    for v in range(n):
        data.clear()
        policy.node(v, data)
        _check_data(data, schema, GraphMLScope.node)
        _node(writer, v, data._body)

    data._scope = GraphMLScope.edge

    def emit(
        e: GraphOutputEdge,
    ) raises {n, schema, mut writer, mut data, mut policy}:
        _check_edge(n, e)
        data.clear()
        policy.edge(e, data)
        _check_data(data, schema, GraphMLScope.edge)
        _edge(writer, e, data._body)

    _visit_edges(graph, emit)
    writer.write("  </graph>\n</graphml>\n")
