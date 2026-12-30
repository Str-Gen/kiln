# D41 · Highest-label push–relabel

[Example](../../examples/push_relabel.mojo) · [Native contracts](../../tests/test_push_relabel.mojo)

`push_relabel_max_flow(n, edges, source, sink)` solves directed
maximum flow using [the existing input and output contracts](../maximum-flow.md).
Borrow a List or read-only span of CapacityEdge with valid dense
endpoints, nonnegative Int64 capacities and distinct terminals.
A graph with fewer than two vertices has no valid call. Empty
edges give zero flow. Keep parallel and antiparallel identities.
Loops carry zero. Reject invalid input and a maximum value above
Int64.max. A large sum of capacities leaving the source is legal.
No caller data is changed or retained, even on failure.

The returned MaxFlowResult owns `value`, one `edge_flows`
entry per input position, forward and reverse `residual_arcs`
at 2i and 2i+1, the residual reachability flags `source_side`
and `cut_edge_indices` in original order including crossing
zero-capacity edges. A flow can contain cycles. Optima need
not use the same edges as Edmonds–Karp. The snapshot survives
input mutation. Editing the snapshot may invalidate it.

## Preflow invariant

Start from the residual-pair laws in CLRS fourth edition §§24.1–2.
Share graph validation, paired allocation and final certificate
assembly with Edmonds–Karp. Saturate every nonloop arc out of s.
Excess is inflow minus outflow. Nonterminals have nonnegative
excess. Set h(s)=V and h(t)=0. A backward BFS from t labels each
other vertex by residual distance to t. A second BFS from s labels
the rest by V plus the distance to s, and vertices that reach
neither terminal get 2V−1 and never receive excess. This satisfies
h(u) ≤ h(v)+1 on every positive residual arc. The source has no
nonloop exit at this point.

Always discharge an active vertex of greatest height, taken from
an array of intrusive buckets indexed by height.
Push the smaller of excess and capacity downhill by one level.
The pair sum stays fixed, the reverse arc is uphill and the
height inequality persists. A skipped positive arc cannot
become downhill while its tail height stays fixed. A newly
positive reverse arc also starts uphill. Thus a cursor per row
suffices until relabeling. A relabel moves the cursor straight to
the arc that set the new height.

Run in two passes. The first handles only vertices below height V.
A vertex at height V or more has no residual path to t, so this
pass already fixes the flow value and the cut. The second pass
starts from exact distances and returns all remaining excess to s.
Rows list forward arcs in input order and then reverse arcs from
the latest edge to the earliest, so flow is returned from the
latest edges first.

Every active vertex has a residual path back to s. Otherwise its
residual reachable set excludes s and has positive total excess,
yet permits no positive incoming original flow, since that would
give an outgoing reverse arc. Hence its height is at most 2V−1.
When the row is exhausted, set height to one plus the least
height of a positive nonloop neighbor. This strictly increases
the height and preserves all inequalities. At termination only
terminals can have excess. The resulting flow is feasible.
No simple residual s-t path can span V height levels in fewer
than V arcs. The final forward search therefore gives a cut of
capacity equal to the flow value. Its reachable set lies in the
source side of every minimum cut since no residual arc crosses
such a cut outward.

## Bounds and review

Each vertex relabels O(V) times. Between two saturating pushes
on an arc it must be reopened in the opposite direction,
requiring the head to rise at least two levels. This gives
O(VE) saturations and O(VE) work on rows. Under highest-label
selection there are O(V² √E) nonsaturating pushes (Cheriyan and
Maheshwari, 1989, see also Cheriyan and Mehlhorn, 1999). The bucket cursor falls
at most as far as heights rise, O(V²) in total.

Heights can lag behind the true distances. Repeat both searches
once relabels have scanned about 6V+2E entries. Exact distances
are at least every valid label, so heights never drop, and the
O(V+E) cost is charged to the relabels that preceded it. With
setup the worst case is O(1+V+VE+V² √E). On a graph without
parallel edges the last term dominates. No dynamic trees.
Auxiliary storage, result size and copy time are O(1+V+E).

Use the existing residual size limits. They cover the V signed
128-bit excess entries, buckets for heights below 2V and paired
indices. Even E times Int64.max fits signed 128
bits under those bounds. Individual residuals stay within their
edge capacities. Narrow only the final value. Allocation still
requires available memory.

Enumerate every cut on 729 ternary directed graphs with three
vertices and six terminal choices, all 4,096 simple four-vertex
digraphs with fixed terminals and 320 seeded multigraphs (4101)
each in two directions. Recompute the intersection of minimum
cuts, residual closure, paired amounts, capacity and conservation.
Compare to Edmonds–Karp as a second check. Exercise 32,768 arcs
in a chain with loops, a disconnected sink, partial spans,
snapshots, a preflow of twice Int64.max and true overflow. The
pinned stdlib has no matching flow solver. See
[measurements](horizon.md#d41).

## Gap relabeling

`push_relabel_max_flow[use_gap=False](n,edges,source,sink)`
turns off the gap test, which is on by default. Input, overflow,
flow and cut contracts stay the same. The two modes may distribute
flow differently. Reachability from s in a maximum-flow residual
network equals the intersection of all minimum source sides,
so the cut agrees even for nonunique optimal flows.

Keep every vertex below height V in a doubly linked list per
height. Suppose u exhausts its cursor at height h < V and is
the only vertex of that height. A positive residual arc leaving
the band h through V−1 for a lower label could only leave u
for h−1 by the height inequality. The exhausted cursor excludes
such an arc. Every residual exit from the band therefore has
height at least V. Raise the entire band to V+1, clearing its lists
and resetting its cursors. This preserves
the inequality on exits and internal arcs and relaxes it on
incoming arcs. Source and sink stay fixed. All labels rise
monotonically. No vertex can enter a second such band once
raised above V.

Levels below V have no holes: a relabel to h leaves a neighbor at
h−1, and emptying a level raises all levels above it. The raise can
therefore stop at the first empty level and costs O(1) per vertex
moved, O(V) in total. Without the test, the periodic searches find
the same regions later.

Run both modes through the exhaustive tiny-cut checks and the
flow and residual validation above. Also compare both with
Edmonds–Karp on all 132 D41 benchmark fixtures, layered graphs,
grids and chains with short cuts (7303), and
a graph with 1,023 incoming branches and one unit of exit
capacity. See the [paired timings](horizon.md#d41-gap-relabeling),
which describe the earlier FIFO implementation.
