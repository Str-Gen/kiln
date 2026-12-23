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

Depth-first search holds only a simple path and a next-arc
cursor per active vertex. Ignore vertices smaller than the
root and earlier vertices on the path, except that an edge to
the root reports the path. Restore a vertex's cursor and mark
when it leaves the path. At a branching vertex, test each
extension by breadth-first reachability to the root, excluding
the current path except the root and all smaller vertices.
A shortest return is simple, so reachability is both necessary
and sufficient. A single-successor vertex needs no probe to
avoid branching. Thus no feasible extension is lost, each
fixed vertex sequence is reached once, and rotation has exactly
one admissible minimum. A search interruption inside a probe
does not report a speculative cycle.

Charge one step for each arc read by the depth-first search
or a return probe. The loop tests for exhaustion **before**
increment, so neither step nor callback count wraps even at
Int.max. The frontier mark reset touches only the previous
probe's queue. Every entry after the first was added by an
arc inspection. Each push and pop is charged to a root or a
step. With constant-time graph queries and sufficient memory
the total time including validation is O(1+V+E+steps) plus
callbacks. Space is O(1+V+E) with no recursion and no retained
output. A copied visitor List can reserve V entries on the
pinned stdlib. To retain only the used length, copy its Span
into a new List sized to that length.

The number of cycles can grow factorially. With unlimited
work, each accepted branch leads to a report. A dead forced
chain ends before another branch can create two children
without testing feasibility. Along any simple prefix there
are at most E candidate arcs, each probe scans O(1+V+E) and
the iteration over roots can start V prefixes. A conservative
bound for C cycles is O((1+V+C)(1+V+E)²) plus callbacks.
No total-work guarantee independent of the output is intended.

## Review

There is no pinned stdlib cycle enumerator. Compare with
canonical words filtered by bit masks on all 65,536 looped
four-vertex digraphs with selected arcs duplicated. Exercise
every budget and cancellation prefix on a dense component,
invalid graphs, empty input, a 65,537-vertex path and ring,
and CSR first-occurrence order. A dead branch with 2⁹²
paths to its last vertex must be pruned within 5,000 steps
before reporting a two-cycle. [Tiernan replay](horizon.md#d62)
checks complete results separately.
