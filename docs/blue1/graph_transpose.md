# D26 · Transpose with arc identity

[Example](../../examples/graph_transpose.mojo) · [Native contracts](../../tests/test_graph_transpose.mojo)

`GraphTranspose(g)` borrows a DirectedGraph. Number its arcs starting
at zero in increasing source order and then in outgoing **row order**.
This is the original CSR destination offset, even when the input log
to [D25](csr_arcs.md) interleaved several sources. A transpose owns
a CSR graph with the same vertices and all arcs reversed, plus an Int
per arc. Incoming arcs occur in increasing original position order.
An empty input produces an empty graph. Isolates, loops and repeated
arcs survive.

`t.graph()` borrows that graph read-only. `t.positions()` borrows
the original indices in transposed CSR order. End either borrow
before moving, replacing or destroying t. `t.original_position(v,i)`
reads one numeric position and rejects invalid vertices or row
indices. All three take O(1) time and space. Subsequent changes to
the input cannot change the snapshot. Positions always refer to the
version used for construction.

## Proof and review

Apply the D25 count and scatter construction to incoming rows
(CLRS 4th ed., §20.1). Count occurrences of each destination, prefix
sum, then traverse sources and rows in reverse, decrementing the
global position and the corresponding row end once per arc. The
global position is exactly the original offset. Each row fills
right to left, so its original positions increase. Each original
offset appears exactly once and stays paired with its endpoints.
A second transpose restores all endpoints. To recover original
edge IDs compose the two position arrays. The second CSR may have
a different order within each row.

Require constant-time, stable DirectedGraph operations and use
the same storage bounds as D25. Check vertex count, cumulative
degree and each endpoint before indexing. An error propagates
without modifying the inputs. Allocation follows List. Time is
O(V+E+1) worst case with V+1+2E result Ints and O(1) scratch.
Copies are independent with the same linear cost.

For all 19,683 three-vertex multigraphs with multiplicity 0–2,
pack (source, destination, id) triples and use stdlib sort to compare
both reversals. Also check interleaved rows, mutation of the original,
rejected accesses and malformed graph adapters. Run a 32,768-edge
skewed case on both storage types (seed 2601). See the
[external replay](horizon.md#d26).
