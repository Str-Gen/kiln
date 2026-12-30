# Streaming Graphviz DOT output

Use [dense graph IDs](graph-storage.md) and the pinned
`std.format.Writer`. A String collects the bytes. A custom Writer
can forward them without retaining the document. No serializer
keeps a reference to the graph or output after the call. All
operations append. End conflicting borrows before calling and
follow the writer's rules for invalidation and storage limits.
Writer methods cannot signal a recoverable I/O failure through
the standard trait. Check the destination separately if necessary.

## F265 · Node statements

[Example](../examples/graphviz_nodes.mojo) · [Tests](../tests/test_graphviz_nodes.mojo)

`write_graphviz_nodes(out, n)` writes one decimal vertex ID,
semicolon and LF for every integer from 0 through n−1. Use it
inside an existing DOT graph or subgraph. No header, closing
brace or indentation is added. A negative count raises before
writing. Zero writes nothing. Isolated vertices need exactly
the same statement as vertices incident to an edge.

The prefix before iteration i declares precisely vertices [0,i).
Each iteration extends it by one without consulting any edges.
For B output bytes this takes O(1+B) work, assuming linear byte
output and ordinary integer formatting. Allow O(1) scratch with
machine Int, excluding the destination. Use the same dense
numbering as CLRS fourth edition §20.1, starting at zero here.

## F266 · Edges and full documents

[Example](../examples/graphviz_edges.mojo) · [Tests](../tests/test_graphviz_edges.mojo)

`write_graphviz_edges(out, graph)` appends the edge block only.
`write_graphviz(out, graph)` appends the whole DOT document.
Use a [DirectedGraph](graph-storage.md) including adjacency lists
and CSR, or a [SimpleUndirectedGraph](blue1/core_numbers.md).
The choice is made at compile time. The header uses digraph or
graph and the name G. Then come all node statements, all edge
statements and a closing brace. Every line ends in LF. Each
edge uses decimal endpoints separated by -> or -- with a space
before the semicolon, matching Boost. Empty graphs still have
a header and footer. Edgeless graphs contribute no edge bytes.

Read rows in increasing vertex order and neighbors in stored order.
Preserve loops and parallel arcs. For a simple undirected graph
the endpoints differ and each pair occurs in both rows. Emitting
only the occurrence with the lower source ID emits each edge once.
Borrow the graph without mutating it. Its vertex count, degrees,
row order and valid endpoint IDs must stay stable. A custom graph
query error propagates and leaves any already written prefix.

With constant-time graph queries use O(1+V+E+B) work for V vertices,
E edges and B output bytes. Each row is visited once and each
incidence once. Use O(1) scratch with no intermediate edge list.
Include destination costs as for node output.

## F267 · Literal labels

[Example](../examples/graphviz_label.mojo) · [Tests](../tests/test_graphviz_label.mojo)

`write_graphviz_label[width](out, text)` appends one double-quoted
[DOT label](https://graphviz.org/doc/info/lang.html) from a borrowed
StringSpan. Empty text yields two quotes. Prefix a double quote
or a backslash with a backslash. Write LF as the two bytes
backslash and n for a centered line break. Preserve HT and all
other UTF-8 bytes except the remaining ASCII controls (including
CR, NUL and DEL), which raise before any output. Supply LF line
endings. A literal backslash followed by N must stay literal under
[escString](https://graphviz.org/docs/attr-types/escString/) label
interpretation. Layout expressions and HTML labels are outside
this operation. Other attribute types may interpret escapes
differently.

Use width 1 for the scalar path or a power of two through 64.
The default follows the target's byte vector width, capped at 64.
Reject controls before writing. Copy intervening text unchanged
and process markers in order. All cut points lie next to ASCII
bytes, preserving UTF-8 even when a vector crosses a code point.
A final group can overlap earlier validated bytes but cannot
overrun either end. Allow O(1+B) work for B input bytes and fixed
width, O(width) scratch and at most 2B+2 output bytes. Include
the writer's own costs.

## F268 · Property writers

[Example](../examples/graphviz_properties.mojo) · [Tests](../tests/test_graphviz_properties.mojo)

`write_graphviz(out, graph, properties)` takes an additional
mutable GraphvizProperties policy. Implement only the methods
needed. The defaults add nothing. Invoke graph(attrs) once even
for an empty graph, then node(vertex, attrs) in ID order, then
edge(edge, attrs) in the order above. Each call receives a fresh
logical attribute list. All effects occur serially. Do not retain
the mutable list, reenter the writer or mutate the graph.

GraphOutputEdge is a detached, constant-size descriptor with
source, target and edge_id. IDs are zero-based in **output order**.
A CSR ID is the original flat position. Separate parallel arcs
have separate IDs. Undirected IDs count emitted pairs only. Assign
[edge properties](property-maps.md) accordingly. Recompute the
association after graph edits that change that order.
An edge count that would exceed Int.max raises before that edge.

GraphvizAttributes() starts empty. It is also a standalone Writable
value. Formatting it repeatedly preserves every assignment.

Use GraphvizAttributes.add(name, value) with borrowed StringSpans.
Names use letters A–Z or a–z, digits after the first character and
underscores. Quote DOT keywords regardless of case. Values always
use the literal label spelling above, including the empty string.
Additions retain their order, including repeated names. Invalid
names and values raise without adding anything. A callback can
handle such an error and continue. A propagated error leaves all
earlier output and policy effects intact, with no bytes from the
failed statement and no later callback. Buffer the complete output
in a separate String if a whole-document commit is required.

The empty list writes nothing. Otherwise surround assignments with
brackets, separating them with comma and space. Graph attributes
use a graph statement immediately after the header. Each assignment
takes amortized O(1+name bytes+value bytes), linear in total across
a document by geometric buffer growth. A single growth may copy
earlier attributes. In addition to F266 and policy costs, retain
O(1+M) scratch for the largest staged statement of M attribute
bytes. Reuse this buffer. Only complete statements reach the writer.
