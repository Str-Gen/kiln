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

## Cycle argument

Start with D42. A feasible edge i from u to v carrying f
admits a forward residual arc at cost c when f < upper, and
a reverse arc at cost −c when f > lower. Represent each by
the original edge index plus one direction bit. The residual
amounts are upper−f and f−lower respectively. Starting from
zero distance at every vertex is equivalent to adding a free
source reaching every component. Apply Bellman–Ford (CLRS
fourth edition §22.1) by scanning both directions in place.

If a complete pass makes no change, the final prices p obey
c + p[u] − p[v] ≥ 0 for each residual arc of cost c. Any other
feasible shipment differs by a circulation in the residual
network. Summing its reduced costs cancels all vertex prices.
Its actual cost change is therefore nonnegative. This certifies
optimality and covers negative edges and disconnected cycles.

Otherwise a change in pass V identifies a vertex whose final
predecessor chain must lead to a cycle. For a last improvement
in pass k, the predecessor improved no earlier than pass k−1
(or is an initial vertex for k=1). An older distance would
already have been available in the previous scan of that arc.
Following V predecessors thus reaches a repetition. A final
parent edge of cost c into v satisfies p[v] ≥ p[u]+c, since
its tail can only have decreased since the relaxation. Around
a cycle at least one inequality is strict. The last update
times cannot all precede those of the children. A loop also
strictly decreases its own tail. The cycle therefore costs
less than zero. Send its bottleneck, preserving conservation
and capacity bounds. Each improvement reduces integral cost
by at least one.

## Limits and review

Let K count improvements. It is at most the sum over edges of
(upper−lower) times absolute cost. This is a pseudopolynomial
bound. No iteration cap or prematurely accepted answer. After
the D42 reduction, worst-case work is O((K+1)(V+1)(E+1)),
including predecessor walks. Each Bellman–Ford run scans at
most 2VE directed residuals. Initialization and certificate
assembly are linear. Storage and independent copying cost
O(V+E+1). The solver uses only native scalar arithmetic.

Widen before negating Int64.min. Even an in-place chain of 2VE
relaxations with unit costs of magnitude 2⁶³ fits a signed
256-bit scalar under D42's count limits. Check distance storage
in bytes before allocation. At optimality shortest paths can
be chosen simple, so each returned price fits signed 128 bits.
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
outside signed 128 bits. Test narrowing at both endpoints and
beyond. The pinned stdlib supplies scalar types and Lists but
no minimum-cost circulation solver. See
[measurements](horizon.md#d44).
