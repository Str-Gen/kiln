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
