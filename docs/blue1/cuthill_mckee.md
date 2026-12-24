# D63 · Cuthill–McKee ordering

[Example](../../examples/cuthill_mckee.mojo) · [Native contracts](../../tests/test_cuthill_mckee.mojo)

`cuthill_mckee(graph, starts, reverse=False)` borrows a
[SimpleUndirectedGraph](core_numbers.md) and a List containing
one start per connected component, isolates included. Process
components in that order. Invalid IDs, duplicates, a second
vertex of a visited component and missing components raise.
An empty graph accepts exactly an empty start List.

Within a component use breadth-first order. Sort only the
newly discovered neighbors of each parent by increasing
static degree, then vertex ID. Reverse mode reverses the
**whole** concatenated order. Return a CuthillMcKeeOrder
owning `order` (position to vertex), `inverse` (vertex to
position), `original_bandwidth` and `bandwidth`. These last
two are maximum absolute endpoint differences before and
after reordering, zero for an edgeless graph. There is no
guarantee that the heuristic improves bandwidth.

Use [automatic ordering](../graph-layout.md#f035--pseudo-peripheral-starts)
to choose the starts and reverse by default. The same layout API
measures bandwidth, profile and wavefront for a supplied order.

## Review

The output doubles as a FIFO with a moving head. Mark at
discovery. By the BFS invariant (CLRS fourth edition §20.2)
each new neighbor has distance one larger than its parent,
and all earlier siblings or children of prior parents retain
precedence. Each component therefore drains exactly once and
every vertex appears exactly once after validation. Invert
after optional reversal. Every edge length is at most V−1
and reversal preserves the absolute differences. The second
adjacency scan computes the new maximum directly. None of
the local state escapes on error.

With kᵤ new children of u, pinned stable tuple sorting uses
O(1+kᵤ log(kᵤ+1)) worst-case time. The kᵤ sum to V minus
the number of starts. Total worst-case time is O(1+E+
V log(V+1)), with O(1+V) extra space and result copy cost.
The scratch pair fits within the simple graph's per-vertex
header bound. Memory must be available. The pinned stdlib
has no equivalent reordering operation.

Compare with a Boolean matrix and repeated minimum selection
on all 1,024 five-vertex simple graphs with reversed duplicate
edges. Check both permutations, inversion and both maxima,
including a 7×11 grid, a star and isolates. Test malformed
start Lists, empty input, copied results, a 32,769-vertex
star and a path of the same size. Starting that path in the
middle raises bandwidth from one to two. The [Boost replay](horizon.md#d63)
fixes equal-degree ordering explicitly.
