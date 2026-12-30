# Breadth-first events and witnesses

## F409 · Collect ordered events

`collect_bfs_events(graph, source)` borrows a stable
[DirectedGraph](graph-storage.md) and returns a List of independent
BFSEvent records. Invalid source (including every source on empty)
or an unrepresentable vertex count raises before traversal. Graph
errors and checked output growth errors propagate. Returned records
remain valid after later changes to the graph. Their row positions
refer to the original graph order.

A vertex event stores its ID in `vertex`, its source distance in
`depth`, and −1 for `target` and `row_index`. Initialize has
depth −1. An edge event uses the originating vertex and its depth,
target and zero-based outgoing position, distinguishing parallel
arcs. BFSEventKind determines the exact sequence.

1. Initialize every vertex in increasing ID order, even unreachable
   vertices. Discover the source at depth zero.
2. Examine each vertex in FIFO order. Examine each outgoing edge in
   row order. For an unseen target deliver tree_edge then discover.
   Otherwise deliver non_tree_edge and gray_target if discovered
   but unfinished, black_target if finished. Self loops see gray.
3. Finish the vertex after its last outgoing event.

CLRS fourth edition §20.2 gives the queue invariant. Mark before
enqueuing. Each target enters at most once, with its minimum distance
because FIFO removes vertices in nondecreasing depth. Remain gray
until the row is complete. Signed (distance + 1) encodes gray or
black, zero means unseen. O(V+E+1) worst-case time, including List
growth, O(V+1) traversal scratch and O(V+E+1) output. Unreachable
edges are never read. Record order is sequential and deterministic.

## F410 · Stop a visitor

`bfs_events(graph, source, visit)` delivers the same events to
a possibly raising callback. Return True after the last finish
if every callback returns True. Return False immediately when
one returns False, including at the last event. Keep the graph
stable throughout. Invalid inputs fail before the first call.
Visitor and graph errors propagate, preserving the delivered
prefix including any callback effects before a raise. No further
edge access, callbacks or synthetic finish events follow a stop
or error. Each record is independent and can be saved. No output
buffer is required. Worst-case O(V+E+1) time plus callbacks and
O(V+1) scratch, including for a short circuit after initialization.

## F411 · Bound the depth

Both event functions accept a keyword `depth_limit` in edges,
default Int.max. Reject a negative limit before initialization.
At a distance equal to the limit deliver normal discover, examine
and finish events, without reading the vertex's out-degree or
neighbors. Limit zero visits only the source after initialization.
No depth arithmetic uses the limit as an array size or increments
the limit. Each shortest path through the boundary has all earlier
vertices strictly inside it. Consequently suppressing boundary
rows preserves discovery distances and order at or below the
limit. Bounds use the edges in the expanded rows only. Source
checks, ownership and immediate termination are unchanged.

## F412 · Retain predecessor edges

`bfs_predecessors(graph, source, depth_limit=Int.max)` returns
an owned BFSPredecessors snapshot. The same source, size, error
and depth rules apply. Record one label per vertex, including
unreachable ones. Every tree_edge stores its originating vertex,
row position and the discovered distance. That transition only
occurs on a white target, so the first parallel arc or shortest
path wins. No per-edge storage or graph references survive.
Worst-case O(V+E+1) time, O(V+1) scratch and result. Deep copies
take O(V+1) time and space. Moves take O(1).

- `len(tree)` returns vertex count. `tree.distance_to(v)`
  returns edge count, zero at the source, −1 if unreachable or
  outside the limit. `tree.edge_to(v)` returns the original
  tree_edge event or None at the source and for missing paths.
  All three take O(1) time and scratch.
- `tree.path_to(v)` returns those events in source-to-target
  order. Source and unreachable yield empty lists. Each parent
  reduces distance by one, so fill an exact-size output from the
  back in O(1+distance) time and output with O(1) scratch. An
  unrepresentable result size raises.
- Each query taking a vertex rejects IDs outside [0,len(tree)).
  The records are independent of later mutations. Positions
  should only be used with rows in the original order.
