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
the potential/reweighting foundation. The successive-shortest-path extension is
also the selected [Boost.Graph design/reference](references.md#boostgraph-minimum-cost-flow).
No textbook or Boost implementation code is copied.

Each original edge has its own residual pair, including antiparallel originals.
Augmentation subtracts from one arc and adds to its paired reverse. Their sum
is the original capacity. Bottleneck augmentation preserves nonnegative
residuals, edge bounds and flow conservation; every augmentation increases the
flow by a positive integer.

Potentials start at zero. On the source-reachable residual network, reduced
costs `c(u,v)+p[u]-p[v]` are nonnegative, so indexed-heap Dijkstra applies.
Complete Dijkstra before updating only reached vertices by `p[v] += d[v]`.
Shortest-path inequalities preserve nonnegative reduced costs, and reversed
path arcs have reduced cost zero. Reachability can only shrink after an
augmentation: newly enabled reverse arcs join vertices already reached. Thus
frozen potentials on unreachable vertices cannot invalidate later searches;
infinity is never added to a potential.

The zero flow has minimum cost at value zero because all original costs are
nonnegative. Augmenting a shortest residual path preserves minimum cost at the
new value (equivalently, no negative residual cycle is introduced). This also
holds for a partial bottleneck augmentation to meet a limit. If no path remains,
residual reachability proves maximality; otherwise the limit is reached. This
establishes both objectives. Nonnegative original costs imply nonnegative,
nondecreasing marginal path costs from the initial zero potentials.

Distances and potentials use scalar `SIMD[DType.int128,1]`, not vectorized
execution. Source potential stays zero. A reached potential equals a shortest
original-cost residual path length and is at most `(V-1)*Int64.MAX`: with no
negative cycles a simple shortest path suffices. Frozen potentials obey the
same bound. Reduced distances and relaxation intermediates are bounded by a
small constant times `V*Int64.MAX`, safely below Int128 limits under the
conservative storage bound `V <= Int.MAX/(2*sizeof(PriorityEntry[Int128]))`.
Infinity is Int128.MAX and cannot equal a real distance. Large unused paths do
not trigger Int64 overflow errors.

Before augmentation, check flow addition and compare the marginal path cost
against `(Int64.MAX-total_cost)//amount` in Int128. Multiply only after this
check: even an Int128 path cost times an Int64 amount could otherwise overflow
Int128. Since marginal costs are nonnegative, rejecting an overflowing partial
optimum cannot reject a representable later optimum. Paired residual sums are
bounded by the original Int64 capacity, so their updates cannot overflow.

## Bounds and stdlib overlap

Let A be the number of successful augmentations. CSR construction and result
extraction cost O(V+E+1). Each full indexed-heap Dijkstra, array reset and
potential update costs O((V+E) log(V+1)); each path update is O(V). There is at
most one final unsuccessful search. Total worst-case time is
**O(V+E+(A+1)(V+E) log(V+1))**, space **O(V+E+1)** including the owned result.
Heap buffer relocation adds O(V) amortized work per search and fits that bound.
Each augmentation increases integral flow by at least one, so A is at most the
returned flow on successful calls. This is a capacity-dependent,
pseudo-polynomial bound, not a strongly polynomial guarantee.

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
large unused paths. These are durable native tests requiring no external source.

`pixi run example-minimum-cost-flow` solves a two-worker assignment: two jobs
cost 4, while the cheapest single assignment costs 1. Reversing an earlier
assignment is necessary to avoid the expensive second job. The runner is also
included in `pixi run example`; tests are included in `pixi run test`.
