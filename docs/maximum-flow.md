# Maximum flow and minimum cut

`max_flow(V, edges, source, sink)` solves directed capacitated multigraphs with
highest-label [push–relabel](blue1/push_relabel.md) in O(V+VE+V² √E) worst-case
time. `edmonds_karp(V, edges, source, sink)` runs the textbook algorithm in O(VE²)
under the same contract. Both are scalar and iterative, and return a feasible
maximum flow with a minimum-cut certificate. This revision uses Mojo
**1.3.0 (421b1046)**. Capacities are **Int64**, establishing exact arithmetic
before generic numeric policies, floating point or warm starts are considered.
There is no SIMD or comparative performance claim.
`push_relabel_max_flow` is the same solver as `max_flow` with a compile-time switch
for the gap test.

## Input and ownership

`CapacityEdge(source, destination, capacity)` contains Int vertex IDs and an
Int64 capacity. Records are mutable, copyable and movable in O(1); construction
itself does not validate. List position identifies each original directed edge.
The solver borrows a `List[CapacityEdge]` or read-only edge span and leaves it unchanged on success or
error. Vertices are fixed dense IDs `[0,V)`. Parallel edges, antiparallel edges,
self-loops, zero capacities, isolated vertices and disconnected graphs are legal.
Loops carry zero flow. Incoming source edges and outgoing sink edges are legal.

All capacities must be nonnegative, even in unreachable components. All endpoints
and both terminals must be valid, and source and sink must differ. Invalid input
raises Error before work allocation. Thus V=0 or V=1 admits no valid call; an
empty edge list with valid distinct terminals returns zero. Each call starts
from zero flow and has no dependency on prior results.

Conservative storage limits are `V <= Int.MAX // (2*sizeof(Int))` and
`E <= Int.MAX // (4*sizeof(ResidualArc))`. Larger counts raise Error; these
bounds protect doubled arc counts, CSR offsets, and individual buffer byte sizes.
Allocation failure otherwise follows stdlib behavior.

## Result and residual-network API

`MaxFlowResult` owns these public fields:

| Field | Contract |
|---|---|
| `value: Int64` | Exact maximum flow, equal to minimum cut capacity |
| `edge_flows: List[Int64]` | Length E; flow on each original edge in input order, between zero and capacity |
| `residual_arcs: List[ResidualArc]` | Length 2E; explicit paired forward/reverse arcs |
| `source_side: List[Bool]` | Length V; exact reachability from source along strictly positive residual arcs |
| `cut_edge_indices: List[Int]` | Every original edge crossing from source_side to its complement, in ascending input order, including zero-capacity edges |

`ResidualArc(source, destination, remaining)` is an O(1) scalar record. Input
edge i owns arcs **2*i** (forward) and **2*i+1** (reverse). For any arc index a,
its reverse is `a ^ 1`, and its original edge is `a // 2`. For original edge
`(u,v,c)` carrying flow f, the pair is `(u,v,c-f)` and `(v,u,f)`.
Both residuals are nonnegative and their sum is c. Antiparallel original edges
have independent pairs; a reverse arc must never be confused with an original
edge in the opposite direction. Self-loops still have two distinct arc indices.
The solver builds these pairs itself; callers never supply reverse-edge maps.

The result exposes a **snapshot**, not a mutable solver state. No borrowed
references escape. Input edits/reordering do not change it: edge indices refer
to the original call's ordering. Independent copies own their buffers; moving
consumes the source. Result copy and destruction cost O(V+E+1), move O(1);
assignment additionally destroys the old destination. Caller edits are allowed
but can invalidate the certificate. No resumable residual mutation API is exposed.

The partition contains source and excludes sink. Sum the capacities at
`cut_edge_indices` to obtain `value`; no second solver invocation is needed.
Conservation holds at every other vertex, with net outgoing flow `value` at
source and net incoming flow `value` at sink. Equal optima are deterministic for
each solver, but the particular flow is not promised to match another solver.
The source side is the intersection of all minimum source sides, so both solvers
report the same cut.

## Arithmetic, invariants and bounds

See [push–relabel](blue1/push_relabel.md) for the proof of `max_flow`. The rest of
this section covers `edmonds_karp`.

Initially each pair is `(capacity,0)`, a feasible zero flow. BFS finds a shortest
residual path in number of arcs. Its bottleneck is strictly positive. Subtracting
it from every path arc and adding it to the paired reverse preserves pair sums,
capacity feasibility, and conservation. Traversing a reverse arc cancels existing
flow on its own original edge. Every path is simple because BFS visits each
vertex once, so loops never enter an augmenting path. All operations are iterative.

Each residual stays between zero and its original capacity, so paired updates
cannot overflow. `max_flow` keeps excess in signed 128 bits and narrows only the
final value. In `edmonds_karp`, before increasing the total, check `value > Int64.MAX-amount`.
Raise Error with no partial result exactly when maximum flow exceeds Int64.MAX:
a failing augmentation already certifies a feasible larger flow. A representable
optimum cannot fail this check. Aggregate input capacities may exceed Int64.MAX;
there is no unnecessary input-sum restriction. Int64.MAX is a valid capacity,
bottleneck and answer; zero is a valid answer.

When sink becomes unreachable, let S be the residual reachable set. Every original
edge leaving S is saturated and every original edge entering S has zero flow
(otherwise its reverse would leave S). Summing conservation over S proves that
the returned flow equals the capacity of this cut, hence both are optimal.

CSR construction and output cost O(V+E+1). BFS distances never decrease between
augmentations. When an arc is saturated on a shortest path and later becomes
critical again, its tail's distance has increased by at least two: restoring
residual capacity requires a shortest path using its reverse. Each of 2E arcs
is therefore critical O(V) times, giving O(VE) augmentations. Each BFS/path pass
costs O(E+1): after one initial O(V) allocation, only vertices visited by the
previous BFS have their parent entries reset. At most 2E+1 vertices can be
visited, regardless of isolated vertices. Consequently total worst-case time of
`edmonds_karp` is **O(V+E+VE²+1)**, commonly O(VE²) on nontrivial connected inputs. Total working
and output storage is **O(V+E+1)**. Preallocated output/arc buffers avoid growth;
constant-time scalar arithmetic and buffer access are assumed, excluding allocator
wall-clock latency. These are algorithmic bounds, not timing claims.

## Foundation, stdlib and validation

CLRS, *Introduction to Algorithms*, **fourth edition §§24.1–24.2**, supplies flow
networks, residual augmentation, the maximum-flow/minimum-cut theorem and the
Edmonds–Karp bound; §24.3 supplies the example's bipartite matching reduction.
Section numbers follow the publisher's [table of contents](https://mitp-content-server.mit.edu/books/content/sectbyfn/books_pres_0/11599/4e_toc.pdf).
No textbook or Boost code is copied.

The original review inspected Mojo 1.1.0 `collections/__init__.mojo`, `collections/list.mojo`
and `algorithm/__init__.mojo`. Those exports contain List/Deque and functional
algorithms, but no maximum-flow solver. Native List provides owning buffers and
an indexed FIFO; existing unweighted graph APIs remain unchanged. Exact stdlib
revision and licenses are recorded in [references](references.md#boostgraph-maximum-flow).

`pixi run test-maximum-flow` verifies all 729 three-vertex directed graphs with
absent/zero/unit edges for all six terminal pairs, plus 200 seeded multigraphs.
An independent oracle enumerates every s-t cut. Tests audit capacity constraints,
conservation, residual pair endpoints/sums, exact residual reachability, cut
membership/capacity, loops, parallel/antiparallel edges, reverse cancellation,
repeat calls, copy/move independence, rejected inputs and arithmetic limits.
The two solvers are audited separately and compared on 60 larger networks (7304).
A 4,095-edge path plus isolated vertices exercises iterative traversal.
Earlier, the Edmonds–Karp version passed the comparison below.
The [pinned Boost comparison](references.md#boostgraph-maximum-flow) compares
994 maximum-flow values with `push_relabel_max_flow` using matching capacities.
Run the allocation example with `pixi run example-network-flow`.
