# D31 · Condensation of directed components

[Example](../../examples/condensation.mojo) · [Native contracts](../../tests/test_condensation.mojo)

The original [SCCResult](../scc-two-sat.md) already owns the
requested graph. Call `strongly_connected_components(g)` and
read `.condensation`. Keep that interface and its topological
component numbering. Each original vertex maps to exactly one
nonempty component. Loops disappear and distinct cross-component
pairs occur exactly once, including when many original vertices
contribute to the same pair. Isolated vertices give isolated nodes.
The empty graph has zero nodes. The snapshot owns both mappings
and adjacency rows. Caller edits may invalidate their correspondence.

## Proof and review

Use the existing iterative Kosaraju passes (CLRS 4th ed., §20.5).
A source component in the condensation precedes its successors in
decreasing maximum finish time, and transpose traversal from its
first unassigned member recovers exactly the SCC. Number these in
traversal order. While processing the entire member group of source
c, stamp a target with c on first emission. Ignore internal arcs.
A different source has a different stamp. Thus every pair occurs
once without a per-row reset or a sort. Each pass is O(V+E+1)
including geometric growth of adjacency rows. The transpose,
auxiliary arrays and independent result use O(V+E+1) space.
Copies have the same linear cost.

Before implementation the native tests confirmed the existing DAG
on all 4,096 loop-free four-vertex patterns with added loops,
duplicate arcs and an isolate, both forward and reversed input
order. Recheck all mutual reachability with separate BFS traversals,
deduplicate independently with Set, run topological_order and verify
all reachability through the quotient. A 32,773-arc case checks
the number of neighbor reads stays linear even when only one DAG
edge survives.

A new failing test exposed an early neighbor access for an implicit
graph reporting an invalid degree. Check each out-degree against
the remaining representable edge count before allocating the
transpose or reading neighbors. Reject oversized vertex counts
and negative degrees. This adds a single O(V) pass. Graph access
must remain stable and constant-time, with valid neighbor IDs.
Allocation failure follows List. See the [external replay](horizon.md#d31).
