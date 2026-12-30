# D42 · Circulation with lower bounds and vertex demands

[Example](../../examples/feasible_circulation.mojo) · [Native contracts](../../tests/test_feasible_circulation.mojo)

`feasible_circulation(n, edges, demands)` borrows Lists of
BoundedEdge(source, destination, lower, upper) and Int64 demands.
Vertex IDs are dense in [0,n). A positive demand means required
**net inflow**. A negative demand supplies its magnitude.
Require exactly n entries and Int64 bounds 0 ≤ lower ≤ upper
on each directed edge. Parallel, antiparallel and loop edges
are valid. Malformed input and unrepresentable layouts raise.
Inconsistent demands are a normal infeasible outcome. An empty
graph with empty Lists is feasible.

The owned CirculationResult gives one of two certificates.

* With `feasible=True`, `edge_flows` lists one feasible Int64
  flow per original edge in input order. Loops use their lower
  bound. `violating_set` is empty.
* With `feasible=False`, `edge_flows` is empty. The n flags of
  `violating_set` identify a vertex subset whose summed demand
  lies outside [incoming lower − outgoing upper, incoming upper
  − outgoing lower], counting only edges crossing the subset.
  Use wide integers when checking sums.

Inputs stay unchanged. No references escape. Copying produces
an independent certificate. Edits can invalidate the result.

## Reduction and proof

Sum demands in signed 128-bit arithmetic. A nonzero sum
violates the whole set, which has no boundary edges. Otherwise
place every lower bound on its edge and let b be demand minus
the resulting net inflow. Route additional amounts using upper
minus lower as capacity. For b < 0 add capacity −b from a
super-source. For b > 0 add capacity b to a super-sink.
The two totals match. Use [D41](push_relabel.md) with its wide
internal aggregate. Feasibility is equivalent to saturating
every auxiliary arc by conservation at each original vertex.
Remove the auxiliary arcs and add back the lower bounds to
recover original flows. Loops are unchanged.

If maximum flow falls short, take the original vertices R on
the residual source side. The cut capacity minus the required
amount is the outgoing slack of R plus Σ b in R. This is
negative, so the sum of demands in R is below incoming lower
minus outgoing upper. This proves the claimed violation by
the cut identity of CLRS fourth edition §24.2.

## Bounds and review

Negate even Int64.min only after widening. Residual imbalances
and sums fit signed 128 bits since the count limits bound V
and E and each original amount uses at most 64 bits. Split a
large imbalance into arcs of at most Int64.max. For magnitude
a > 0 count them as 1 + floor((a−1)/Int64.max). Check the sum
of counts plus E against residual graph limits before allocation.
An original demand needs at most two chunks and each lower bound
adds at most one per endpoint. Thus the transformed graph has
V+2 vertices and O(V+E+1) edges. The reduction and recovery are
linear, storage and copy cost O(V+E+1). With E' = V+E+1 the
solver takes O((V+2)E' + (V+2)² √E') worst-case time. Allocation requires available memory.

No matching pinned stdlib solver exists. Enumerate all integral
flows for 256 interval combinations on four edges and 49 demand
vectors each. Add 512 seeded graphs (4201), loops, parallel and
opposing arcs. Check each positive result by reconstructing net
inflows and each negative result from the original crossing bounds.
Test aggregate demand beyond Int64, Int64.min supply, a required
flow of twice Int64.max, validation before early infeasibility
and independence of copies. See [measurements](horizon.md#d42).
