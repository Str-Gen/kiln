# GraphML output

This writer uses dense IDs and the standard Mojo Writer. Text is
UTF-8 under the [XML 1.0 fifth edition character rules](https://www.w3.org/TR/2008/REC-xml-20081126/#charsets).
Reject U+FFFE, U+FFFF and controls below U+0020 except HT, LF and
CR. A valid Mojo String already excludes unpaired surrogates.
Escape ampersand, both angle brackets and both quotes. Use numeric
character references for CR and for HT and LF inside attributes
to preserve values through XML whitespace normalization. Entity
spelling in the input is ordinary text. No raw markup is accepted.

## F269 · Declare typed keys

[Example](../examples/graphml_keys.mojo) · [Tests](../tests/test_graphml_keys.mojo)

`GraphMLSchema()` starts empty. `schema.add[T](scope, name)`
consumes a nonempty XML-compatible String and returns an owned
`GraphMLKey[T]`. Choose GraphMLScope.graph, node or edge.
Reject duplicate (scope, name) pairs and invalid text before
insertion. Scope is part of the name lookup. There is no removal.
Names are case-sensitive. Each key gets a global zero-based
`id()` in declaration order. `scope()` reports its domain.

| Mojo T | GraphML type |
|---|---|
| Bool | boolean |
| Int32 | int |
| Int or Int64 | long |
| Float32 | float |
| Float64 | double |
| String | string |

`len(schema)` and the key accessors take constant time. A schema
is move-only. Keys are constant-size copyable handles. They retain
a distinct shared identity token, so a move or later registration
preserves the association. Keeping keys past schema destruction
retains only the token. Do not edit private metadata.

Use `out.write(schema)` to append just the declarations, empty for
no keys. The pinned Dict preserves insertion order through growth.
Its next size is the next key ID. Iteration emits key0, key1 and
so on without sorting. For K fields and N total name bytes allow
O(1+K+N) storage and O(1+output bytes) traversal work. Insertion
takes expected amortized constant table work plus linear validation
and hashing in the name length. Charge rehashes and any key
comparisons separately. Collisions can make a lookup linear and
a rebuild quadratic in K. No borrowed text survives a call.

## F270 · Write node records

[Example](../examples/graphml_nodes.mojo) · [Tests](../tests/test_graphml_nodes.mojo)

Start with `GraphMLData(schema, GraphMLScope.node)`. This move-only
buffer snapshots the current key count, scope and identity without
borrowing the schema. `data.add(key, value)` requires the declared
type. It rejects foreign, later, wrong-scope and repeated keys,
invalid XML text and nonfinite numbers. Rejection leaves the
buffer unchanged. Fields may be omitted. Additions borrow values
and own their serialized text in call order. Use finite numbers
in the pinned Mojo spelling, 1 or 0 for booleans. In a nonempty
all-space string encode the first space as a character reference
as Boost does. Keep empty strings distinct from omitted fields.

`write_graphml_node(out, vertex, data)` appends an n-prefixed
decimal node ID and its data. A negative ID or non-node buffer
raises before writing. The two-argument overload writes a node
without fields. The caller supplies enclosing XML and matching
declarations for standalone records. Writers borrow inputs only
for the call. A record can be emitted multiple times.
`data.clear()` removes all fields for reuse and preserves the
identity, scope and snapshot size. `len(data)` is the current
field count, available in O(1).

Initialize in O(1+K) time and space for K schema keys. A flag
per key marks presence and a list of used indices limits clear
to O(1+fields). Check membership before appending, then mark the
slot exactly once. Allow O(1+encoded bytes) amortized per addition
and O(1+output bytes) for writing, excluding the destination's
own costs. Buffer growth can copy earlier fields. Storage is
O(1+K+largest encoded record) across reuses. The serializer
never builds a tree of XML nodes.

## F271 · Write edge records

[Example](../examples/graphml_edges.mojo) · [Tests](../tests/test_graphml_edges.mojo)

`write_graphml_edge(out, n, edge, data)` appends one edge record
for a graph with n vertices. Use a
[GraphOutputEdge](graphviz.md#f268--property-writers) with source,
target and edge_id, in that order. The ID becomes e followed by
its decimal digits. The two vertex references use the same n
prefix and decimal numbering as node records. Self-loops are
valid. Parallel edges differ by ID. Omit data for a bare record.

Check n, both endpoints, the edge ID and the scope of any supplied
data before writing. Reject endpoints outside [0,n), including all
edges when n is zero. Reject negative counts or IDs. These checks
are local. Standalone callers must provide matching node and key
declarations and unique edge IDs in the enclosing document.
Borrow all inputs only for this call. Use constant scratch and
O(1+output bytes) work for fixed-width machine integers, plus
destination costs. Formatting never consumes or clears the data.

## F272 · Write a document

[Example](../examples/graphml_document.mojo) · [Tests](../tests/test_graphml_document.mojo)

`write_graphml(out, graph)` appends one UTF-8 document with graph G,
even with no vertices. Supply an empty destination for a standalone
file. Use any [DirectedGraph](graph-storage.md) with stable valid
rows, or a [SimpleUndirectedGraph](blue1/core_numbers.md). Borrow
the graph for the call. The same [edge walk](graphviz.md#f266--edges-and-full-documents)
gives dense output IDs for both formats. List nodes first, including
isolates. A directed loop has one record and every parallel arc has
its own. A simple undirected edge is emitted once from the lower
endpoint. All integer counts must fit Int.

For typed fields use `write_graphml(out, graph, schema, policy)`.
Only implement the GraphMLProperties callbacks you need. Call
graph(data) once, then node(vertex, data) for each vertex in ID
order, then edge(edge, data) in output order. Each receives an
empty GraphMLData with the matching scope. The mutable policy
can count calls or read its own maps. Do not retain, replace or
reenter the record buffer. Do not mutate the graph or schema.

The graph and edge counts use the dense adjacency model of CLRS
fourth edition §20.1. Before node v the document contains exactly
nodes [0,v). Before edge i all endpoints are therefore declared and
the document has exactly edges [0,i). The shared visitor advances
the counter once per emitted edge. Each field references an earlier
declaration because key membership checks the schema identity,
snapshot size and scope. Errors propagate before the affected record
is emitted. A partial document and earlier policy effects remain.
Use a scratch String if the whole operation must commit at once.
Check device-specific write errors separately from the nonthrowing
Writer interface. The operation retains no borrows.

With K keys and B total output bytes, allow O(1+K+V+E+B) work plus
user callbacks and destination costs. All internal passes are
linear, including clearing only present fields. Use O(1+K+M)
scratch for the largest staged record of M bytes. Live storage
does not grow with the number of records. Callbacks with ordered
effects and the graph traversal run on the calling thread.

### Borrowed text

`data.add_text[width](key, span)` accepts a StringSpan for a String
key. The field checks and serialized result are the same as for
add. The input may be unaligned and its lifetime ends independently
of the record. Select width 1 for the scalar baseline or a power of
two through 64. By default add and add_text use the target byte
width capped at 64. Additional scratch is O(width). Only the scan
of independent bytes uses SIMD. Output follows byte order.

For valid UTF-8 only forbidden ASCII controls and the UTF-8 lead
byte EF can begin a forbidden XML character. The vector predicate
checks for either, falling back to exact code-point validation
on a candidate. This admits valid EF sequences such as U+FFFD.
Next build a mask of the six punctuation or CR bytes to encode
per full vector. Visit set bits from low to high and finish the
tail one byte at a time. Every cut lies next to an ASCII byte,
regardless of how the input characters cross vector boundaries.
This preserves the scalar spelling and never reads past the span.
