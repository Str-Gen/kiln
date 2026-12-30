# D62 · Simple directed cycles

[Example](../../examples/directed_cycles.mojo) · [Native contracts](../../tests/test_directed_cycles.mojo)

`directed_cycles(graph, visit, max_steps=budget)` borrows a stable
[DirectedGraph](../graph-storage.md). Pass a nonnegative Int
budget and a visitor accepting a borrowed List of distinct
vertex IDs. Its final edge returns to the first vertex, which
is the smallest. A self-loop gives a one-element List. Collapse
parallel arcs. Rotations count once, opposite directions count
separately when their cyclic orders differ. Visit roots in
increasing order and neighbors in first occurrence order.
Copy the List to keep a cycle beyond its call. Stop at once
when the visitor returns false.

The CycleSearchResult contains the status, steps used and
reported callback count. Only CycleSearchStatus.complete
certifies a complete enumeration. A false callback counts and
gives cancelled even on the last report. Exhausted means the
next arc inspection would exceed the budget. The sequence so
far remains a valid prefix in either case. An empty graph
completes at zero cost. Initial validation, deduplication
and component decomposition are outside the search budget.

## Correctness and cost

Check the vertex and raw arc storage limits, degrees and
neighbor IDs before the first callback. Deduplicate each row
with a source stamp. By CLRS fourth edition §20.5, all vertices
of a cycle lie in one strongly connected component. Drop arcs
between components. Scan the remaining rows by increasing
source to find the largest predecessor of each potential root.
If that predecessor is missing or smaller than the root, no
cycle with this minimum can close here.

This is Johnson's circuit algorithm (SIAM J. Comput. 4(1), 1975).
Depth-first search from the root holds only a simple path and a
next-arc cursor per active vertex. Ignore vertices outside the
root's component. An edge to the root reports the path. A vertex
is blocked while it is on the path. If it leaves without having
led to a report, every way from it back to the root meets the
path, so it stays blocked and waits for its successors. When a
vertex leaves after a report, release it and, transitively, all
vertices waiting for it. Blocking never hides a feasible extension,
so reports come in the order of a plain search by neighbor order.

A finished root leaves its component. If a later vertex of that
component can still be a root, first split the remaining members
into strongly connected components with Tarjan's algorithm. Then
each root searched lies on a cycle.

Charge one step for each arc read by the path search or by a
component split. The loop tests for exhaustion **before**
increment, so neither step nor callback count wraps even at
Int.max. Every vertex handled by a search or split has an arc
that is read there, and waiting arcs are linked and released at
most once per read. With constant-time graph queries the total
time is O(1+V+E+steps) plus callbacks under any budget. Space is
O(1+V+E) with no recursion and no retained output. A copied
visitor List can reserve V entries on the pinned stdlib. To
retain only the used length, copy its Span into a new List sized
to that length.

The number of cycles can grow factorially. Johnson shows that no
vertex is released twice without a report in between, so at most
O(V+E) time passes between reports of one root. Each root has a
report that also pays for one component split. C cycles therefore
take O((V+E)(C+1)) time plus callbacks.

## Review

There is no pinned stdlib cycle enumerator. Compare with
canonical words filtered by bit masks on all 65,536 looped
four-vertex digraphs with selected arcs duplicated. Exercise
every budget and cancellation prefix on a dense component,
invalid graphs, empty input, a 65,537-vertex path and ring,
and CSR first-occurrence order. A dead branch with 2⁹²
paths to its last vertex must be pruned within 5,000 steps
before reporting a two-cycle. [Tiernan replay](horizon.md#d62)
checks complete results separately. Random graphs also compare
the exact report order with an unpruned search. The recorded
timings describe the earlier version with a reachability probe
per branch.
