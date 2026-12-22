# D28 · Streaming directed DFS

[Example](../../examples/dfs_events.mojo) · [Native contracts](../../tests/test_dfs_events.mojo)

`dfs_events(graph, visit)` walks a borrowed DirectedGraph in ascending
root order and stored outgoing row order. The nonraising visitor
receives one DFSEvent at a time. Return True to continue or False to
cancel immediately, including after the last event. The call returns
True only if no visit cancelled. Empty graphs complete with no calls.
The graph must stay stable. An invalid size raises before traversal.
A graph access error propagates. Previous visitor effects remain
visible on failure or cancellation.

Each event is an independent value. Its kind is one of DFSEventKind.
A discover or finish event names the vertex and has target and
row_index −1. An edge event names its source in vertex, its target
and the outgoing row index distinguishing parallel arcs. A tree_edge
precedes discovery of a new child. A back_edge reaches an active
ancestor or the source itself. A forward_edge reaches an already
finished descendant. A cross_edge reaches another finished vertex.

## Proof and review

Use CLRS 4th ed., §20.3. The stack stores exactly the active path.
Advance the top frame before descending so the next outgoing
position survives the child traversal. A zero discovery number
means unseen. A positive number denotes an active vertex. Negate
the discovery number on exit. For a finished target, a later
discovery than the active source places the target inside that
source's subtree. An earlier discovery means a distinct completed
subtree. This also distinguishes a duplicate of a tree edge after
the child returns. Discovery numbers run through V. No event-count
product or two-tick timestamp is needed.

Each vertex enters and exits exactly once, and every directed
edge is classified once. A complete traversal emits 2V+E events
using at most V frames and V Int marks. Time is O(V+E+1) plus
visitor work. Space is O(V+1) plus visitor storage. The scalar
algorithm requires stable constant-time DirectedGraph access,
the built-in vertex count limit and ordinary List allocation.
It never materializes the stream. Each event costs O(1) to copy.

Compare a recursive model using ancestry walks on all 531 digraphs
through three vertices, plus a multigraph with all classes, on
both adjacency and CSR inputs. Compare parent choices with the
existing DFS. Check every possible cancellation on a 12-event
stream, graph errors, and a 150,000-vertex path closing to its
root. The deep case checks nesting and consumes 450,000 events
without collecting them. See the [external replay](horizon.md#d28).
