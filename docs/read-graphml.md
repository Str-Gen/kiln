# GraphML input

Read the [writer's GraphML subset](graphml.md) with arbitrary
nonempty case-sensitive string identifiers. The first stages accept
the canonical tree from [read_property_xml](property-xml.md).
They borrow it for the call and produce independent snapshots. Treat
the tree representation as a precondition for these stages. Use the
document reader to validate input bytes as well. Use unprefixed tag
names. There is no namespace expansion or external schema lookup.

## F317 · Index key declarations

`GraphMLKeys(tree)` requires a graphml element. Inspect its direct
key children in order, even after graph records. An empty set is
valid. Do not validate graph contents at this stage. Require
nonempty id and attr.name, one of the six writer types for attr.type,
and at most one default element with character data and comments.
The for attribute accepts graph, node, edge and all. Absence means
all. A duplicate id fails even if the scope differs. Names may
repeat. `GraphMLReadError.key(i)` or `duplicate_key(i)` identifies
the zero-based key ordinal. An invalid outer element gives
`envelope()`. Ignore extra XML attributes.

`len(keys)` and `keys[i]` cost O(1). Subscript returns a declaration
borrowed until the owner dies or moves. Out-of-range positions raise
`index()`. Each GraphMLDeclaration has id, name, optional scope
(None means all), dtype and optional default_value.
`accepts(scope)` checks the domain in O(1). `keys.index(id)` returns
an optional ordinal in expected O(1+id bytes), linear in total key
bytes under collisions. The index and ordered list grow together
after each valid declaration, so the first position is never lost.

`GraphMLType.parse(text)` produces a detached GraphMLValue. Bool
accepts true, false, 1 or 0. Signed decimal Int32 and Int64 and
finite Float32 and Float64 use the library's integer and decimal
parsers, with optional leading plus, full consumption and no spaces.
Float32 narrows a correctly rounded Float64, rejecting overflow
and nonzero underflow to zero. This two-step conversion may double
round. Strings preserve even empty input. Invalid fields raise
`value()`. Parsing takes O(1+bytes) time and space. Typed values
and declarations own their strings and copies take linear space
and time in stored bytes plus O(1).

Construction and deep copies take expected O(1+b) time and storage
for b input bytes including markup. Hash collisions may take
O(1+b²) time. Defaults are stored once per key.

[Example](../examples/graphml_declarations.mojo) · [Tests](../tests/test_graphml_declarations.mojo)

## F318 · Number declared vertices

`GraphMLNodes(tree)` requires exactly one direct graph child.
It indexes only that graph's direct node elements. The first
gets vertex zero, then one, and so on. Ignore edges and data at
this stage. A graph may contain no vertices. A missing or
empty ID raises `node(i)` and the second occurrence raises
`duplicate_node(i)` at node ordinal i. A missing or extra graph
raises `graph()`. Entity references have already been decoded.
No Unicode normalization, numeric parsing or prefix stripping
is applied to IDs.

Use `len(nodes)` and `nodes[i]` in O(1). Subscript borrows a
String until the snapshot moves or dies and raises `index()`
on invalid indices. `nodes.index(id)` returns an optional Int
with the same costs as a key lookup. The ordered names and Dict
are inverses because insertion rejects an existing ID before
assigning the next position. A deep copy has independent storage.
Construction and copies have the same bounds as F317.

[Example](../examples/graphml_nodes_in.mojo) · [Tests](../tests/test_graphml_nodes_in.mojo)

## F319 · Resolve edges after numbering vertices

`GraphMLTopology(tree)` builds a GraphMLNodes table, then resolves
direct edge children in XML order. Forward references therefore
work. Both endpoints must be explicitly declared. An edge ID is
optional, nonempty when present and unique among edges. Keep loops,
parallel edges and the endpoint order, including for undirected
graphs. Require graph edgedefault of directed or undirected.
A directed override on an edge must be a boolean agreeing with
that default. Ignore property data at this stage.

A missing or invalid default raises `graph()`. Errors `edge(i)`,
`endpoint(i)`, `duplicate_edge(i)` and `direction(i)` identify
respectively malformed attributes, undeclared endpoints, repeated
IDs or conflicting or malformed directed flags at zero-based edge i.
No partial topology escapes. Empty graphs are valid.

Use `nodes()` for a borrowed vertex index, `directed()` for direction,
`len(topology)` for the edge count and `topology[i]` for a borrowed
GraphMLLink with source, target and optional id. These cost O(1).
Out-of-range indices raise `index()`. Borrows end before the owner
moves or dies. `edge_index(id)` looks up a named edge with the costs
of F318. Deep copies and construction have F317's bounds.

`adjacency()` returns an independent AdjacencyListGraph in
O(1+V+E) time and space. Use one directed arc per edge. For
undirected graphs also emit its reverse unless it is a loop.
Each source row receives exactly its incident outgoing arcs in
input order by construction. Preserve duplicates and isolates.
Require the resulting counts to fit [graph storage](graph-storage.md).
See CLRS, fourth edition §20.1 for adjacency lists.

[Example](../examples/graphml_topology.mojo) · [Tests](../tests/test_graphml_topology.mojo)

## F320 · Read a complete typed graph

`read_graphml[width=1](source)` borrows UTF-8 for this call and
returns an independent GraphMLDocument. Input and error offsets,
nonnegative `max_bytes`, `max_nodes`, `max_depth` and their defaults
match [read_property_xml](property-xml.md#f315--read-one-document).
The node limit counts XML nodes, including attributes. XML
failures, including empty input, become `GraphMLReadError.xml(reason)`.

Read keys before topology and both before property data. Require
exactly one graph. Apart from declarations, accept graphml containing
key and graph elements, graph containing data, node and edge, and
node or edge containing data. Ignore comments and XML space between
elements and unused attributes, including schema URLs and ordering
hints. Reject other structural content with `unsupported()`. Data
contains only text and comments. Resolve each key by id, enforce its
scope, require a valid value and reject repeated data on one record.
`data(scope, record, field)` locates an invalid field by its scope,
zero-based record number and zero-based data position in that record.
A missing graph ID is allowed, an explicitly empty one fails.

The snapshot's `keys()` and `topology()` lend the corresponding
indices until a move or destruction. `property_count()` counts
explicit data fields. These are O(1). `graph_id()` copies an optional
String in O(1+ID bytes) time and space. Use
`value(scope, record, id, use_default=True)` with graph record zero
or the node or edge ordinal. Reject an invalid record with `index()`,
then an unknown or out-of-scope key with `lookup()`. Return a detached
optional GraphMLValue. Prefer explicit data, including an empty
string, then a declared default if enabled, else None. Expected time
and space are O(1+ID bytes+returned bytes). Hash collisions can cost
linear time in all stored keys and fields.

The property table uses a disjoint record number for each domain
and the declaration index. Parsing visits nodes and edges in exactly
their index order. Each data field therefore maps to its own record
even when all edges precede all nodes. No defaults are expanded into
per-record copies. For b input bytes allow O(1+b) expected time and
space including the temporary tree. Copies have the same bounds.
Hash collisions can make time O(1+b²). No partial snapshot escapes.

[Example](../examples/read_graphml.mojo) · [Tests](../tests/test_read_graphml.mojo)
