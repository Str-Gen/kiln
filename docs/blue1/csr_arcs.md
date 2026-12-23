# D25 · Direct CSR construction

[Example](../../examples/csr_arcs.mojo) · [Native contracts](../../tests/test_csr_arcs.mojo)

`CSRGraph(vertex_count, arcs)` takes an unsorted List of (source,
destination) Int pairs. The graph owns independent buffers and borrows
the input only during construction. Use the existing
[CSR queries](../graph-storage.md) and their view lifetimes.
Duplicates and self-loops are retained, and row order follows the
input. An empty log gives V isolated vertices. V=0 requires an empty
log. Apply the same representability limits as the mutable graph.
Validate every endpoint in [0,V) before allocating either graph
buffer. Allocation failure follows stdlib List.

Target O(V+E+1) worst-case time with exactly V+1 offsets, E destinations
and constant scratch. Read each pair a constant number of times.

## Proof and review

Use the adjacency representation in CLRS 4th ed., §20.1 with the
stable scatter of §8.2. Count by source into the offset array and
take inclusive prefix sums, including the final zero sentinel.
The cursor at u then equals the exclusive end of row u. Scan pairs
backwards. Just before placing a pair, the suffix already placed
in its row follows the input order, and the cursor equals the row
start plus the number still to place. Decrementing before the write
is therefore in bounds. Rows are disjoint. Final cursors are the
row starts and the sentinel remains E, even if the last rows are
empty. Counts and prefixes never exceed E. No sorting, per-row
allocation or extra cursor buffer is needed.

Compare all ordered logs of length 0 through 4 on 0 through 3
vertices with nested stdlib Lists and the existing adjacency
conversion. A skewed 65,537-pair input (seed 2501) checks isolates,
capacities and independence after overwriting and clearing the
original List. Reject invalid last pairs, including one after a
valid edge at the largest allowed V, before allocating the graph.
See the [external replay](horizon.md#d25).
