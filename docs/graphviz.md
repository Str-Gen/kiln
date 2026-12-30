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
