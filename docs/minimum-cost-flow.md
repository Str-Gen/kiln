# Minimum-cost flow

`min_cost_flow(V, edges, source, sink, *, flow_limit=None)` returns an owning
`MinCostFlowResult(value, total_cost, edge_flows, residual_arcs)`. Each
`CostEdge(source, destination, capacity, cost)` describes a directed edge with
Int64 capacity and per-unit cost. The solver maximizes flow, then minimizes cost
among flows of that value. An optional nonnegative Int64 limit caps the first
objective: an infeasible limit returns the greatest attainable value, not an
error. Omit the limit for minimum-cost maximum flow.

## Contract

The solver borrows a `List[CostEdge]` or a read-only edge span. Output edge
indices are relative to the supplied sequence.

- Vertex IDs are dense in `[0,V)` and terminals must be valid and distinct.
  Negative or unrepresentable storage sizes raise. Thus a zero-vertex graph
  cannot have valid terminals. With valid terminals an empty edge list returns
  value/cost zero and empty flow/residual lists.
- Every original capacity and cost must be nonnegative, including disconnected,
  zero-capacity and self-loop edges. Negative original costs, supplies/demands,
  lower capacity bounds and warm starts are outside this first API. Input is
  fully validated even for limit zero. Limits below zero raise.
- Parallel and antiparallel edges remain distinct by input position. Self-loop
  flows are zero. Zero costs and zero capacities are accepted. Internal reverse
  arcs have negated costs and are allowed to carry residual capacity.
- Every call starts at zero and borrows the input without mutation. The result
  owns its buffers; changing input later does not update it. No references or
  iterators escape. Copying the result costs O(E+1), moving O(1); arbitrary
  caller edits can invalidate its certificate. Record construction/copy/move
  is O(1) and does not validate fields.
- `edge_flows[i]` lies in `[0,capacity[i]]`. Residual arcs reuse `ResidualArc`
  from maximum flow: indices `2*i` and `2*i+1` are forward/reverse, with
  remaining capacities `capacity[i]-flow[i]` and `flow[i]`. Costs are implicit
  in the original edge and its negation. Unlike `MaxFlowResult`, this result
  does not expose a cut: a limited result need not be a maximum flow.
- Return value and total cost must fit Int64. Otherwise raise with no partial
  result and no input mutation. Allocation failures follow stdlib behavior.
  There is no arbitrary small-cost or aggregate-capacity restriction.
- Equal heap priorities break ties by vertex ID; outgoing arcs are scanned in
  input order, and only strict improvements replace parents. This makes repeat
  calls deterministic, without promising the same edge flows as other solvers.

## Algorithm, invariants and arithmetic

CLRS, *Introduction to Algorithms*, **fourth edition §§24.1–24.2** supplies
residual networks and augmenting paths; **§22.3** supplies Dijkstra and **§23.3**
the potential/reweighting foundation. Capacity scaling is due to Edmonds and Karp
(1972). The [Boost.Graph reference](references.md#boostgraph-minimum-cost-flow)
uses successive shortest paths without scaling.
No textbook or Boost implementation code is copied.

Each original edge has its own residual pair, including antiparallel originals.
Augmentation subtracts from one arc and adds to its paired reverse. Their sum
is the original capacity.

First compute the value F, the smaller of the limit and the maximum flow, with
[push–relabel](blue1/push_relabel.md). A new source edge of capacity equal to the
limit caps it. Then give source an excess of F and sink a deficit of F and start
from the zero flow. A flow that balances both within the capacities exists.

Work in phases with scale D, from the largest power of two at most F down to one.
Potentials start at zero. During a phase every residual arc of capacity at least
D has nonnegative reduced cost `c(u,v)+p[u]-p[v]`:

1. At the start, fill each arc of capacity at least D whose reduced cost is
   negative. Its reverse then has positive reduced cost. Its ends take the
   imbalance. All costs are nonnegative, so the first phase fills nothing.
2. While some vertex has excess at least D, run Dijkstra from it over arcs of
   capacity at least D until the first vertex with a deficit of at least D is
   settled, at distance L. Add `min(d[v]-L, 0)` to the potential of each reached
   vertex. This keeps reduced costs nonnegative and makes them zero on the path.
   Send as much as the path, the excess and the deficit allow, at least D.
3. If no such deficit can be reached, the reached set has no exit of capacity D.
   No later path of this phase can pass through it, so its vertices need no
   further search until the next phase.

With scale one, every residual arc is covered and a path always exists, since
the remaining imbalances can be balanced. The final flow is feasible, has value
F, and nonnegative reduced costs rule out negative residual cycles, so its cost
is minimum for that value.

Potentials and distances use scalar `SIMD[DType.int128,1]`. After a search, a
shifted vertex lies on a residual path from the root with reduced costs of zero,
so its potential differs from that of the settled deficit by at most the original
costs of two simple paths, `2V*Int64.MAX`. The range of potentials therefore
grows by at most that much per search. Filling signed 128 bits would take more
than 2^60 vertex-search pairs. Large unused paths do not trigger Int64 overflow
errors.

Reject a value above Int64.MAX before the cost phase. Add the products of
flows and costs in signed 256 bits, which hold every sum of E products, and
narrow only the final total. Residuals never exceed the original Int64 capacity.

## Bounds and stdlib overlap

Let m be V+E. When a phase ends, the vertices with excess at least D lie in sets
without an exit of capacity D. Any balancing flow must carry their excess out, so
it is at most mD in total, plus D for each smaller deficit. The next phase starts
with O(m) units of its scale D/2, and filling arcs adds less than two units each.
Every path removes at least one unit, and each vertex fails at most once. A phase
thus makes O(m) searches, and there are at most log2(F)+1 phases. One search costs
O(m log(V+1)) with the indexed heap and touches only what it reaches. Worst-case
time is **O(1+m log(F+1) · m log(V+1))** plus **O(1+V+VE+V² √E)** for the
value. The bound is polynomial in the input length. Space is **O(V+E+1)**
including the owned result.

Inspected Mojo 1.1.0 collection/algorithm exports and List source at the pinned
revision recorded in references. They expose owning List and BinaryHeap but no
flow solver. This implementation uses List, the existing IndexedPriorityQueue
specialized for Int128, and the existing ResidualArc representation. The
maximum-flow API is unchanged. No SIMD or performance advantage is claimed.

## Validation and example

`pixi run test-minimum-cost-flow` covers exhaustive enumeration of all feasible
flows on 240 deterministic small multigraphs, each vertex as source (the next
vertex cyclically as sink), and limits 0, 1, 2, 3 and unlimited. Independent
checks verify conservation, residual pairs,
costs and absence of negative residual cycles. Additional cases exercise reverse
rerouting, isolated vertices, invalid inputs even at limit zero, result copies,
determinism, deep paths, exact Int64 boundaries, aggregate/product overflow and
large unused paths. Another 180 networks (7309) with capacities up to 15·2^40 are
checked by the same certificates, with values from `edmonds_karp`, at four limits.
Values next to powers of two and a dead end with large capacity cover the scales.
These are durable native tests requiring no external source.

`pixi run example-minimum-cost-flow` solves a two-worker assignment: two jobs
cost 4, while the cheapest single assignment costs 1. Reversing an earlier
assignment is necessary to avoid the expensive second job. The runner is also
included in `pixi run example`; tests are included in `pixi run test`.
