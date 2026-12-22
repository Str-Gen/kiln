# Strongly connected components and 2-SAT

The scalar foundation is CLRS, *Introduction to Algorithms*, **fourth edition
§§20.3–20.5**: DFS finishing order, topological ordering and SCC decomposition.
The implication-graph reduction below extends that foundation to 2-CNF formulas.
Both implementations are iterative, use pure Mojo and own their results.
See [D31](blue1/condensation.md) for the Mojo 1.3 condensation checks,
including the early rejection of unrepresentable degrees.

## SCC API and invariants

`strongly_connected_components[G: DirectedGraph](graph) -> SCCResult` borrows
any graph satisfying the existing dense-ID, stable-neighbor, constant-time
accessor contract. Both `AdjacencyListGraph` and `CSRGraph` are tested.
Loops, parallel edges, isolated vertices and disconnected graphs are valid.

The result owns three public fields:

- `component_ids[v]`: a dense component ID in `[0,len(components))`.
- `components[c]`: nonempty vertex lists partitioning `[0,V)`.
- `condensation`: an `AdjacencyListGraph` with one vertex per component and
  exactly one edge for each distinct cross-component edge pair in the input.
  It contains neither loops nor parallel edges.

Every condensation edge goes from a **smaller ID to a larger ID**. Thus component
IDs already provide a topological order. Traversal is deterministic for fixed
vertex and neighbor order, but IDs and member order are not canonical under edge
reordering. Empty graphs return empty lists and a zero-vertex condensation.
The result survives graph mutation/destruction. Copy is deep; public fields may
be edited, after which the original invariants need not hold.

Kosaraju first computes DFS finish order on the input. It then explores the
transpose in decreasing finish order, marking vertices when pushed. The SCC
finish-order theorem makes each new traversal discover exactly one previously
unassigned SCC, in source-to-sink order of the original condensation. Each
vertex is pushed at most once in that pass. The existing DFS uses explicit
frames, so neither pass uses recursion proportional to graph depth.

For condensation, scan all original edges grouped by their source component.
A destination stamp records the last source component that emitted that edge;
this removes duplicates in constant time per edge without hashing or sorting.
Each vertex/edge is visited a constant number of times. Geometric List growth
sums to linear copying across each complete traversal. Total worst-case work is
**O(V+E+1)**, with **O(V+E+1)** auxiliary and output storage, including the
transpose. This assumes constant-cost allocation per allocated cell and the
DirectedGraph accessor laws. Individual adjacency appends remain amortized O(1).
Graph buffer limits are checked by the underlying graph implementation;
allocation failure follows stdlib behavior. Custom graphs must satisfy the
trait's laws; this routine is not a validator for malformed custom graphs.

## 2-SAT API and proof

`TwoSAT(N=0)` fixes the variable universe. Literals are **signed one-based Ints**:
`k` means x_k, `-k` means NOT x_k. Zero and magnitudes greater than N raise.
Returned assignment index `k-1` is the value of x_k.

| Operation | Behavior | Bound |
|---|---|---|
| `TwoSAT(N)` | Empty formula; reject negative/unrepresentable counts before doubling | O(N+1) time/space |
| `variable_count()` / `clause_count()` | Read counts, including zero | O(1) |
| `add_clause(a,b)` | Append `(a OR b)`; validate both literals and capacity before mutation | Amortized O(1); O(C+1) worst growth |
| `solve()` | Owned `Optional[List[Bool]]`: assignment or `None` for UNSAT | O(N+C+1) worst-case time/space |
| `.copy()` | Independent owning formula | O(N+C+1) |

`(a,a)` represents a unit clause; `(a,-a)` is a tautology. Duplicates and
tautologies are retained. A zero-variable formula returns a **present empty
assignment**, distinct from `None`. Solving is read-only and recomputes from
scratch after each change; prior assignments remain independent. Assignment
choice is deterministic for fixed clause order, with no minimality promise.
There is no unsatisfiability certificate beyond the explicit absent assignment.
Invalid input raises Error, while logical unsatisfiability is an ordinary result.
Negative extremes are rejected before negation, and constructor/edge-count
checks avoid overflow. No mutable graph or storage views escape.

Internally, variable k has positive vertex `2*(k-1)` and negative vertex
`2*(k-1)+1`; XOR with 1 complements a vertex. Clause `(a OR b)` adds
`NOT a -> b` and `NOT b -> a`. Two implications per clause give 2N vertices
and 2C edges, so SCC solving is linear in variables plus clauses.

If x and NOT x share an SCC, either truth choice forces its opposite along an
implication path, proving UNSAT. Otherwise set x true exactly when its positive
component ID exceeds its negative component ID. This respects all implications:
if `a -> b` had true a and false b, topological order and the companion edge
`NOT b -> NOT a` would imply
`id(a) <= id(b) < id(NOT b) <= id(NOT a) < id(a)`, a contradiction.
Thus all clauses hold. The same argument permits non-strict inequalities for
edges inside a component. SCC ordering is a documented dependency of the solver.

## Validation and references

`pixi run test-scc-two-sat` runs durable native tests, also included in
`pixi run test`. They cover all 531 graphs on 0–3 vertices against independent
Floyd–Warshall reachability; seeded multigraphs; exact condensation edges,
deduplication and topological IDs; adjacency/CSR equivalence; deep copy and
20,000-vertex chains/cycles. Solver tests exhaust all 1,024 subsets of the ten
unordered clauses on two variables, use truth tables after every insertion in
64 seeded 24-clause sequences with up to seven variables, and cover empty,
invalid/extreme literals, unit contradictions, copy/move isolation and a
20,000-variable implication chain. Run `pixi run example-scc-two-sat` for both APIs.

Mojo 1.1.0 List owns the buffers and Optional distinguishes UNSAT from an empty
solution. Inspected collection/algorithm export inventories do not expose SCC
or 2-SAT. Generic graph specialization follows the
[metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/) and
[conceptual article](https://www.modular.com/blog/metaprogramming); the exact
pinned compiler is the syntax authority.

The [pinned Boost.Graph SCC comparison](references.md#boostgraph-scc-and-2-sat)
compares partitions, not arbitrary component numbering. No direct Boost 2-SAT
solver counterpart has been identified; that external comparison is deferred.
No timings or speed advantage are claimed.
