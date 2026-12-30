# Reading Graphviz DOT

The [writer](graphviz.md) uses decimal vertex names and preserves
parallel arcs. The reader also accepts symbolic identifiers. See
[reference scope](references.md#graphviz-input) and the
[DOT language](https://graphviz.org/doc/info/lang.html).

## F333 · Tokens and identifiers

`DOTLexer(text)` borrows UTF-8 in O(1). Keep its storage stationary
until all lexer copies expire. Each copy advances independently.
`next[width]()` returns an owned `DOTToken` with kind, normalized
value and half-open byte bounds. Blank input and exhaustion return
a repeatable `end` token with both offsets at the input length.
`DOTError` reports byte offsets and leaves the cursor unchanged.

Unquoted names begin with a letter, underscore or non-ASCII byte
and can also contain digits. Six ASCII keywords ignore case.
Numerals allow a minus and one decimal point, require at least one
digit and retain their spelling. Quoted IDs always remain identifiers,
even for keywords. Remove escaped quotes and backslash-LF continuations,
keep other escapes literal and join quoted parts separated by a plus.
This is the DOT lexical value. Label-specific layout escapes such as
backslash-n remain for the application. Skip ASCII whitespace,
line comments introduced by two slashes or a hash, and non-nesting
block comments. Reject unsupported punctuation, including HTML IDs.

The scan advances by a whole token or raises. Quoted scans test
unaligned groups of 1, 2, 4, 8, 16, 32 or 64 bytes, consuming markers
in order. Width one is the scalar default. ASCII markers split only
at UTF-8 boundaries. The work per successful call is linear in bytes
examined plus one, including trivia after quoted strings to detect
concatenation. A full pass is O(1+n) time for n bytes, since any
such trailing trivia is scanned at most twice. Scratch uses O(width)
plus the owned result. An error may scan the remaining input.

## F334 · Scoped attributes

`read_dot_attributes[width](text)` consumes one or more adjacent
bracket groups, allowing empty groups. Each entry is an identifier,
equals and an identifier. A comma or semicolon may follow an entry.
For duplicate keys the last value wins, even across groups. Unquoted
keywords cannot be keys or values. Empty text, trailing input and
missing keys or values raise with a byte offset. The returned
`Dict[String, String]` owns all names and values. With ordinary
hashing expect O(1+n) time and space for n bytes, including lexing.
Adversarial collisions can cause quadratic work.

`DOTDefaults()` starts at depth zero with three empty maps for
`DOTScope.graph`, `.node` and `.edge`. Use `set(scope, key, value)`
to copy any key and value including empty strings. `apply(scope, map)`
copies all entries, doing nothing on empty input. `attributes(scope)`
returns an independent snapshot. Changes affect only future snapshots.
An `enter()` inherits all current settings. `leave()` restores them,
raising `DOTError.no_parent` without changes at the root.

Each nested edit records its overwritten value or absence. An entry
mark gives the first change in that scope. Undoing edits backward to
that mark restores precisely the parent, including repeated assignments
and shadowed empty values. Depth lookup costs O(1), entry amortized
O(1). Under ordinary hashing expect amortized O(1) per change plus
key and value bytes copied, including saved values. Leaving costs
one such operation per reverted change plus O(1). Applying a map
adds the cost of scanning its capacity. Snapshots take time and space
linear in retained map capacity plus copied text. Memory holds the
three maps, active history and marks plus retained container capacity.
There is no full schema copy on scope entry.

## F335 · Named nodes and chains

`DOTTopology(directed, strict=False)` starts with zero nodes and
edges. It owns all data and copies deeply. The O(1) accessors
`directed()`, `strict()`, `node_count()` and `edge_count()` report
the chosen options and logical sizes. `index(name)` returns a dense
ID or None. IDs follow first appearance and distinguish exact UTF-8
spellings, including empty names. Use `node(i)` and `edge(i)` for
read-only records. End these borrows before any mutation, move or
drop. Both require zero-based indices below the corresponding count
or raise `DOTError.index(i)`. They take O(1) time and space.

`add_node(name, defaults, attrs)` returns the ID. Copy node defaults
only on first creation and then apply explicit attributes.
`add_chain(names, defaults, attrs)` requires at least two names and
rejects shorter inputs before mutation. It creates missing nodes
from left to right with current node defaults. Each consecutive pair
gets the edge defaults and explicit attributes. Return the number of
new edges. Both operations borrow all inputs for the call. The last
two parameters default to empty settings.

Ordinary graphs preserve loops and parallel edges in encounter order.
In strict mode index the ordered pair for directed edges or the pair
of sorted IDs for undirected edges. A repeated pair keeps its original
orientation, position and defaults. Apply only the new explicit
attributes. A loop has one possible pair. Thus each strict index
entry points to precisely the first occurrence of that connection.

`adjacency()` returns an independent [adjacency list](graph-storage.md)
in O(1+V+E) time and space, preserving incidence order. Include one
reverse incidence for each undirected non-loop. Require representable
sizes. As in CLRS fourth edition §20.1, an isolate retains an empty row.

For ordinary hashing expect O(1+name bytes) per lookup. For m supplied
names expect amortized O(1+m) work plus their total bytes and all
dictionary scanning and copying, including defaults and explicit
attributes applied to each record. Colliding keys can require a full
table scan. New nodes and edges use O(1) amortized words per record
plus owned names, attributes and dictionary capacity. An individual
growth can relocate an entire list or rebuild a hash table.

## F336 · Graphviz documents

`read_graphviz[width](text)` consumes one complete DOT graph or digraph,
optionally strict and optionally named. It returns a `DOTDocument` with
owned optional `name`, root graph `attributes` and `topology`. The latter
has the [chain semantics](#f335--named-nodes-and-chains) above.
Empty braces are valid. Missing headers, blank input, mixed edge
operators and trailing documents raise `DOTError`. The operation
borrows input only for the call and exposes no partial result.
Token errors and unexpected tokens use zero-based UTF-8 byte offsets.

The accepted subset covers [Kiln output](graphviz.md), explicit node
and chain statements, graph, node and edge defaults, graph assignments,
optional semicolons and nested blocks. Blocks can be anonymous or
introduced by `subgraph` and an optional unique name. They scope
defaults lexically. Every node and edge belongs to one shared topology.
Closing a block restores the parent defaults. The flattened result
discards membership and local graph attributes. Reject repeated named
blocks, subgraphs as endpoints, HTML IDs and comma-separated node
lists. The default also rejects ports. Pass [`ports=True`](#f427--port-qualified-edge-chains)
to retain them on edges. No layout or escape expansion follows lexical
decoding.

After a complete statement the topology represents all prior nodes
and edges in encounter order. The current maps apply exactly those
defaults active in the enclosing blocks. An iterative loop and the
scope log avoid call stack growth. For n bytes, expected amortized
time is O(1+n) plus the cost of scanning, copying and updating maps
per statement and expanded record. Defaults or chain attributes can
expand quadratically. Hash collisions may increase the work further.
Space is O(1+n) plus the result, retained dictionaries and active
history including saved text. Require representable sizes. The scan
width has the same constraints as the lexer.

## F425 · Port separators

`DOTLexer.next[width]()` returns `DOTTokenKind.colon` for one
unquoted colon outside comments. The token owns the one-byte
value and source bounds. Consecutive separators remain separate
tokens. A colon inside a quoted ID, including concatenated
segments, stays in that ID. A colon in a comment is ignored.
The F333 cursor, empty-input and complexity rules still apply.
This token alone gives no meaning to a port or direction.

## F426 · Endpoint descriptors

`read_dot_endpoint[width](text)` requires one node ID followed by
zero, one or two colon-prefixed IDs, with ordinary DOT comments
and quoting. Require exactly one complete endpoint. Empty input,
a missing part, a third colon or any trailing token raises
DOTError.syntax at the offending byte or end. Lexical errors
retain the lexer diagnostics and width rules.

The returned DOTEndpoint owns a String name and an Optional
DOTPort. A port owns its first String and an optional second
String, called compass. A single suffix such as `:sw` stays one
component. Its interpretation as a port name or compass direction
depends on the node. Preserve the second ID verbatim, including
nonstandard spellings. Quoted empty strings are present. No
layout or port existence checks. All input may be released
afterward. Parsing and deep copies take O(1 + bytes) work and
space. Fieldwise constructors consume their owned arguments.

## F427 · Port-qualified edge chains

Pass `ports=True` to `read_graphviz` to accept F426 endpoints
on node and edge statements. The default retains F336 syntax.
Only the name identifies a node. A standalone node statement
discards its port. Each chain link owns independent source_port
and target_port fields on DOTEdge. Unqualified endpoints have
None. A middle endpoint contributes to both adjacent links.
These annotations have no effect on adjacency, attributes or
default scopes. The reader retains the F336 bounds with extra
linear work and space for expanded port text.

`DOTTopology.add_endpoints(endpoints, defaults, attrs)` borrows
a span of DOTEndpoint values and has the same defaults, return
value, short-chain rejection and invalidation as add_chain.
Time is expected amortized linear in occurrences and bytes plus
map operations and attribute copies. Store at most two ports
per edge, copying strings into the topology. A strict repeat
updates only explicit ports and attributes. An omitted port
preserves the previous value. Keep the first edge orientation.
For an undirected reverse, swap the incoming ports to match
that orientation. A loop uses written order. Non-strict edges
always retain their own endpoint records.

## F428 · Emit a flattened document

`write_dot_document[width](document)` borrows a DOTDocument and
returns an independent String. Reparse with `ports=True`. Even
an empty graph gets its header and braces. Preserve the optional
name, strictness, directedness, root attributes, nodes (including
isolates) in ID order and all logical edges in stored orientation
and order. Emit the effective attributes on each record in Dict
iteration order, which can vary. Original comments, defaults,
block membership and formatting cannot be recovered.

Quote each ID separately, including empty IDs, reserved keywords,
compass spellings and IDs containing colons. Escape quotes while
preserving existing backslash pairs as required by the F333 lexer.
If an odd backslash run ends an ID or precedes a quote or LF,
the lexer would consume a delimiter or change the value. Such
manually constructed text raises `DOTError.unrepresentable(i)`
at the unmatched backslash's byte offset within that ID. A failure
yields no partial result. The source remains untouched.

Use the F333 widths. For representable sizes, time is linear
in emitted bytes plus dictionary scan extents, including deleted
slots. Space is the growable result and O(width) scan scratch.
An endpoint name appears once for each incident occurrence.
