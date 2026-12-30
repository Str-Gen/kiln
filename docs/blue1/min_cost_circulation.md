# D44 · Exact minimum-cost circulation

[Example](../../examples/min_cost_circulation.mojo) · [Native contracts](../../tests/test_min_cost_circulation.mojo)

`min_cost_circulation(n, edges, costs, demands)` uses the
[bounded directed graph and net-inflow demands of D42](feasible_circulation.md).
Supply one signed Int64 unit cost per edge, even for a loop or
a fixed flow. All inputs are borrowed. Parallel and antiparallel
edges have independent costs. Negative-cost circulations count
toward the optimum even in disconnected components. All upper
bounds are finite. Empty input is feasible with cost zero.

The owned MinCostCirculation result has a `feasible` flag. On
success `edge_flows` lists an optimal flow in input order,
`total_cost` is its exact Int64 cost, `potentials` gives one
signed 128-bit price per vertex, and `violating_set` is empty.
If infeasible, the latter field gives the D42 cut certificate.
Both other Lists are empty and total_cost is zero. Reject
invalid input or storage bounds and an optimum outside Int64.
No intermediate objective is narrowed. Failure never changes
the inputs. Editing returned fields may invalidate a certificate.

## Scaling argument

Start with D42. A feasible edge i from u to v carrying f
admits a forward residual arc at cost c with capacity upper−f, and
a reverse arc at cost −c with capacity f−lower. Hand this network to
the scaling phases of
[minimum-cost flow](../minimum-cost-flow.md#algorithm-invariants-and-arithmetic).
They begin at the largest power of two at most the greatest capacity
of an arc with negative cost. Each phase fills arcs of negative reduced
cost and enough capacity, then moves the resulting excess to deficits along
shortest paths. The start is feasible, so undoing the filled arcs always
balances the network, and the last phase ends with a circulation
in which every residual arc has nonnegative reduced cost.

Any other feasible shipment differs by a circulation in the residual
network. Summing its reduced costs cancels all vertex prices.
Its actual cost change is therefore nonnegative. This certifies
optimality and covers negative edges and disconnected cycles.

Finally run one Dijkstra search with reduced costs from a virtual source
joined to every vertex at cost zero. The resulting distances p are the
returned prices, at most zero and obeying c + p[u] − p[v] ≥ 0 for each
residual arc. They depend only on the optimal flow.

## Limits and review

Let m be V+E and U the largest upper−lower. There are at most
log2(U)+1 phases with O(m) searches each. After the D42 reduction,
worst-case work is O(1+m log(U+1) · m log(V+1)), polynomial in the
input length. Storage and independent copying cost O(V+E+1).
The solver uses only native scalar arithmetic.

Widen before negating Int64.min. Potentials and distances fit signed
128 bits by the bound given with the scaling phases. At optimality
shortest paths can be chosen simple, so each returned price fits
signed 128 bits as well.
Multiply each flow and cost in signed 128 bits, sign-extend to
256 bits and sum there. Even E times 2¹²⁶ fits. Only the exact
final cost is checked against Int64. Allocation still requires
available memory.

Enumerate all bounded flows for 243 ternary edge-cost vectors
and six demand choices, plus 640 seeded multigraphs (4401).
Verify balances, bounds, totals and both residual price
inequalities. Include loops, a disconnected profitable cycle,
negative reverse costs, a 257-edge cycle in both scan orders,
prices outside Int64 and opposing products with a partial sum
outside signed 128 bits. Certify 240 more networks (7310) with
intervals up to 2⁴³ by the price inequalities, and check that each price
is attained by a tight arc or zero. Test narrowing at both endpoints and
beyond. The pinned stdlib supplies scalar types and Lists but
no minimum-cost circulation solver. See
[measurements](horizon.md#d44).
