# D41 · FIFO push–relabel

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
other vertex by residual distance to t or V+1 if unreachable.
This initialization satisfies h(u) ≤ h(v)+1 on every positive
residual arc. The source has no nonloop exit at this point.

Use a pinned Deque for FIFO discharge. Queue a nonterminal exactly
when its excess becomes positive. At most V−2 vertices wait.
Push the smaller of excess and capacity downhill by one level.
The pair sum stays fixed, the reverse arc is uphill and the
height inequality persists. A skipped positive arc cannot
become downhill while its tail height stays fixed. A newly
positive reverse arc also starts uphill. Thus a cursor per row
suffices until relabeling.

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
O(VE) saturations. Consider the sum of heights of active
vertices, including one in discharge. Each nonsaturating push
reduces it by at least one, each saturation increases it by
O(V) at most, and relabels increase it by O(V²) in total.
Row rescans cost O(VE) overall. With setup this gives a
conservative O(1+V+E+V²E) worst-case bound. No dynamic trees
or periodic global relabels. Auxiliary storage, result size
and copy time are O(1+V+E).

Use the existing residual size limits. They cover the V signed
128-bit excess entries, heights through 2V, paired indices and
rounded queue capacity. Even E times Int64.max fits signed 128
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

## Optional gap relabeling

`push_relabel_max_flow[use_gap=True](n,edges,source,sink)`
retains the input, overflow, flow and cut contracts above. The
default remains ordinary FIFO. The two modes may distribute flow
differently. Reachability from s in a maximum-flow residual
network equals the intersection of all minimum source sides,
so the cut agrees even for nonunique optimal flows. The D42
reduction continues to use the original discharge order.

In the optional mode, count vertices at each height strictly
below V. Suppose u exhausts its cursor at height h < V and is
the only vertex of that height. A positive residual arc leaving
the band h through V−1 for a lower label could only leave u
for h−1 by the height inequality. The exhausted cursor excludes
such an arc. Every residual exit from the band therefore has
height at least V. Raise the entire band to V+1, removing its
population entries and resetting its cursors. This preserves
the inequality on exits and internal arcs and relaxes it on
incoming arcs. Source and sink stay fixed. All labels rise
monotonically. No vertex can enter a second such band once
raised above V.

An ordinary relabel updates the counts at its old and new
heights when in range. The gap scan costs O(V) each time but
moves at least one active nonterminal permanently above V.
There are at most V distinct such vertices and at most 2E by
incidence. Thus all scans cost O(VE), the previous row traversal
bound still applies, and the extra space is O(V). On instances
without useful gaps these counters and scans can add work.

Run both modes through the exhaustive tiny-cut checks and the
flow and residual validation above. Also validate the gap
variant against Edmonds–Karp on all 132 D41 benchmark fixtures
and a graph with 1,023 incoming branches and one unit of exit
capacity. See the [paired timings](horizon.md#d41-gap-relabeling).
