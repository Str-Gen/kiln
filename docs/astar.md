# A* for a single source and goal

Run `pixi run example-astar` for a grid with a captured Manhattan
heuristic. Call `astar(V, edges, source, goal)` for a zero heuristic
or pass a fifth argument, a non-raising callable from Int to Int64.
As for [Dijkstra](weighted-graph-algorithms.md), edges are directed
`WeightedEdge` records in a List or read-only span, with dense vertex
IDs in [0,V). Zero weights, loops and parallel arcs are valid.

## Contract

- Validate all endpoints, both query vertices and every nonnegative
  Int64 weight, even for an unreachable component or source equal to goal.
  Negative or oversized counts and any invalid input raise Error.
  Every query on a zero-vertex graph is invalid.
- The supplied heuristic h must be nonnegative, in edge cost units, zero
  at the goal and consistent on every arc u → v of weight w, meaning
  h(u) ≤ w + h(v). Evaluate it once per vertex in increasing ID order
  on valid input and check the values before search.
- `AStarResult.distance` is None for an unreachable goal. In that case
  `vertices` and `edge_indices` are empty. Otherwise the distance is an
  exact Int64, the vertices run from source through goal, and each
  intervening edge index identifies the original edge in the supplied
  List or span. A trivial path contains one vertex and no edges.
  Only an unrepresentable optimal distance to this goal raises for cost
  overflow. A high-cost detour or unrelated vertex is harmless.
- `settled` counts removals from the queue, including the goal.
  `examined_edges` counts outgoing arcs scanned, including loops.
  `relaxations` counts strict improvements, including first discovery
  by an arc. Input is borrowed and unchanged. Results own all path data.
  Editing the input later does not remap edge IDs.
- The frontier contains one entry per discovered, unsettled vertex.
  Its priority is (g+h, h, vertex ID). Scan arcs in input order and keep
  the first witness on equal cost. Every predecessor is already settled.
  This takes O(E+V log(V+1)) worst-case time on valid nonempty graphs,
  plus heuristic work, and O(V) search space beyond adjacency.

## Why the first goal pop suffices

Apply the Dijkstra invariant (CLRS fourth edition, chapter 22) to
reduced weights w + h(v) − h(u). Consistency makes these nonnegative.
Path sums telescope to g(v) + h(v) − h(source), so the queue orders
tentative reduced costs up to a constant. If a popped cost were too
large, the first unsettled vertex on a cheaper path would already
have a strictly smaller queue key from its settled predecessor.
Thus popped costs are final, including the goal, and no popped vertex
needs reinsertion. Strict updates keep parents earlier in settlement
order even on zero cycles.

Use signed 128-bit arithmetic for g and priorities. A settled simple
prefix has at most V−1 arcs. One more edge and one estimate give an
upper bound of (V+1) × Int64.max, below the signed 128-bit sentinel
for supported Int sizes. Narrow only the final goal cost. Unlike
single-source Dijkstra, this query need never represent every reachable
distance in Int64.

Validation, estimate caching and compressed adjacency preparation take
O(V+E) plus callback time. The default zero-fills the table and skips consistency
checks since all weights are checked nonnegative. Search initializes
O(V) state, pops at most V times and examines at most E arcs, each
triggering at most one insertion or decrease in amortized O(1).
`astar[IndexedDijkstraQueue](...)` uses a binary heap instead, for
O((V+E) log(V+1)) with the same result and counts. Geometric buffer
growth costs O(V) in total. Reconstruction follows and reverses the
parent chain in O(k+1) time and space for k returned vertices. Results
copy in O(k+1) and move in O(1). Allocation follows stdlib List.
Keep the search serial and scalar because each minimum and relaxation
depends on previous queue updates.

The pinned stdlib `collections/binary_heap.mojo` supplies maximum
extraction. Tests reverse the ordering and discard stale labels to
compare costs and work counts without indexed updates. Other checks
enumerate simple paths on all 729 ternary three-vertex graphs and
compare larger graphs against Dijkstra. Run `pixi run test-astar`.
See [Boost.Graph](references.md#boostgraph-point-to-point-a) for tie handling.

## Serial grid measurements

Follow the [single-thread protocol](references.md#single-thread-measurements).
Use row-major w × w grids with unit arcs, appending right then down
neighbors and each immediate reverse. Search first to last cell.
Cases 0 and 1 are open, 2 and 3 omit both directions across the
horizontal midline. Even cases use zero and odd cases Manhattan.
No random input. Each batch repeats max(2, floor(32768/w²)) times.
Consume paths and compare distance (−1 unreachable) plus vertex count.

Times are µs/query, median (minimum–maximum). Initial and public include
all checks, adjacency construction and result allocation. Initial uses
an explicit callback even for zero. Prepared columns (Boost, indexed and
stdlib lazy labels) exclude graph and h construction and validation,
include fresh search arrays, heap, path reconstruction and destruction.
Use Boost's visitor as in the trace and precompute the same estimates.
Tie order and visitor exception overhead differ. Lazy labels use the
same adjacency, wide costs and tie order, with up to O(E+1) heap entries.
Settled is the public Kiln count. These timings describe the indexed
binary heap, which was the default when they were taken.

| CPU w case | Boost | Initial | Public | Indexed | Stdlib lazy | Settled |
|---|---|---|---|---|---|---|
| intel 8 0 | 4.90 (4.71–4.93) | 5.97 (5.88–6.23) | 5.22 (5.10–5.61) | 4.29 (4.16–4.53) | 2.39 (2.34–2.45) | 64 |
| intel 8 1 | 3.61 (3.50–3.73) | 3.85 (3.74–4.07) | 3.87 (3.80–4.11) | 2.06 (1.99–2.24) | 1.14 (1.12–1.20) | 15 |
| intel 8 2 | 1.56 (1.50–1.61) | 3.55 (3.48–3.60) | 2.90 (2.85–2.94) | 2.01 (1.87–2.09) | 1.00 (0.98–1.07) | 32 |
| intel 8 3 | 1.65 (1.57–1.68) | 4.65 (4.58–4.76) | 4.69 (4.61–4.79) | 3.01 (2.88–3.07) | 1.78 (1.77–1.81) | 32 |
| intel 128 0 | 1225.57 (1162.27–2383.76) | 3233.77 (3198.97–3352.27) | 3019.15 (2955.57–3151.73) | 2555.79 (2522.88–2627.23) | 1296.30 (1287.86–1303.92) | 16384 |
| intel 128 1 | 88.86 (87.44–91.38) | 748.28 (741.93–766.98) | 756.93 (747.03–794.08) | 85.58 (83.44–99.00) | 39.63 (38.98–40.94) | 255 |
| intel 128 2 | 506.62 (503.62–553.68) | 1837.16 (1831.11–1861.31) | 1611.87 (1595.78–1653.66) | 1163.37 (1156.41–1185.09) | 586.17 (581.86–590.70) | 8192 |
| intel 128 3 | 444.98 (411.90–454.81) | 2705.73 (2641.83–2883.62) | 2690.36 (2639.36–2798.05) | 2013.69 (1984.51–2099.54) | 2157.82 (2138.86–2184.55) | 8192 |
| amd 8 0 | 1.96 (1.96–1.98) | 2.60 (2.59–2.72) | 2.43 (2.43–2.47) | 1.97 (1.97–1.98) | 1.13 (1.12–1.13) | 64 |
| amd 8 1 | 1.57 (1.57–1.59) | 1.68 (1.67–1.69) | 1.71 (1.70–1.72) | 0.96 (0.96–0.97) | 0.56 (0.56–0.56) | 15 |
| amd 8 2 | 0.62 (0.62–0.62) | 1.54 (1.53–1.54) | 1.34 (1.34–1.35) | 0.90 (0.89–0.90) | 0.50 (0.49–0.50) | 32 |
| amd 8 3 | 0.64 (0.64–0.64) | 1.94 (1.93–1.96) | 1.99 (1.98–2.02) | 1.30 (1.30–1.30) | 0.83 (0.83–0.83) | 32 |
| amd 128 0 | 467.64 (454.56–476.08) | 1210.25 (1205.95–1218.28) | 1165.41 (1159.87–1168.28) | 1029.95 (1028.44–1032.28) | 560.46 (558.79–571.96) | 16384 |
| amd 128 1 | 16.73 (16.62–16.77) | 239.80 (232.31–255.15) | 242.37 (237.67–244.70) | 30.51 (30.33–31.29) | 14.86 (14.61–15.79) | 255 |
| amd 128 2 | 190.06 (185.17–196.84) | 666.73 (658.61–673.80) | 603.04 (596.04–605.29) | 469.62 (467.26–471.06) | 242.20 (240.21–247.34) | 8192 |
| amd 128 3 | 142.56 (142.32–143.98) | 1005.63 (998.69–1013.73) | 1025.47 (1015.62–1034.57) | 799.73 (797.49–812.21) | 947.92 (941.84–948.71) | 8192 |

Skipping the redundant zero consistency scan lowered the median for all
four zero cases on each CPU. A separate table-free specialization also
changed generated code for guided queries and repeatedly lost about 10%
on AMD's blocked 128² grid, so both modes share one loop. Manhattan
settled only 255 of 16,384 vertices on the large open grid. It settled
the same 8,192 as zero on the disconnected grid and cost more on both
CPUs. Preparation can dominate when pruning succeeds.
