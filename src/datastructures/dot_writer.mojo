"""Flatten a DOT document while preserving the reader's literal IDs."""
from ._lane_search import _Hits
from .dot_defaults import _Attrs
from .dot_ports import DOTPort
from .dot_reader import DOTDocument
from .dot_tokens import DOTError, _QuoteHit


def _id[w: Int](mut out: String, text: StringSpan) raises DOTError:
    out.write('"')
    var b = text.as_bytes()
    var i = 0
    var piece = 0
    var hits = _Hits[w]()
    while i < len(b):
        var pos = hits.next(b, i, _QuoteHit())
        if pos == len(b):
            break
        if b[pos] == 34:
            out.write(text[byte=piece:pos], '\\"')
            piece = pos + 1
            i = piece
        else:
            # F333 preserves these pairs including two backslashes.
            # A lone final slash would consume the closing quote.
            if pos + 1 == len(b) or b[pos + 1] == 34 or b[pos + 1] == 10:
                raise DOTError.unrepresentable(pos)
            i = pos + 2
    out.write(text[byte=piece:], '"')


def _attributes[w: Int](mut out: String, attrs: _Attrs) raises DOTError:
    if not len(attrs):
        return
    out.write(" [")
    var comma = False
    for field in attrs.items():
        if comma:
            out.write(", ")
        _id[w](out, field.key)
        out.write("=")
        _id[w](out, field.value)
        comma = True
    out.write("]")


def _suffix[w: Int](mut out: String, port: Optional[DOTPort]) raises DOTError:
    if port:
        out.write(":")
        ref p = port.value()
        _id[w](out, p.name)
        if p.compass:
            out.write(":")
            _id[w](out, p.compass.value())


def write_dot_document[
    width: Int = 1
](document: DOTDocument) raises DOTError -> String:
    """Return a flattened, owned DOT graph with all explicit endpoint ports.

    Borrow the document and preserve encounter order. Emit braces even
    when empty. Use DOTLexer widths. Reject unrepresentable escapes by
    byte offset within an ID. Linear time in output plus attribute scan
    extents, O(width) scratch excluding the result. See docs/read-graphviz.md.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid DOT scan width"
    ref g = document.topology
    var out = String()
    if g.strict():
        out.write("strict ")
    if g.directed():
        out.write("digraph ")
    else:
        out.write("graph ")
    if document.name:
        _id[width](out, document.name.value())
        out.write(" ")
    out.write("{\n")
    if len(document.attributes):
        out.write("  graph")
        _attributes[width](out, document.attributes)
        out.write(";\n")
    for i in range(g.node_count()):
        ref node = g.node(i)
        out.write("  ")
        _id[width](out, node.name)
        _attributes[width](out, node.attributes)
        out.write(";\n")
    for i in range(g.edge_count()):
        ref edge = g.edge(i)
        out.write("  ")
        _id[width](out, g.node(edge.source).name)
        _suffix[width](out, edge.source_port)
        if g.directed():
            out.write(" -> ")
        else:
            out.write(" -- ")
        _id[width](out, g.node(edge.target).name)
        _suffix[width](out, edge.target_port)
        _attributes[width](out, edge.attributes)
        out.write(";\n")
    out.write("}\n")
    return out^
