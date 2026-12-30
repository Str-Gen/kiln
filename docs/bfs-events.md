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
