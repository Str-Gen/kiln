# Static forest queries

`RootedForest`, `BinaryLiftingLCA`, `HeavyLightDecomposition` and
`HeavyLightTree[M: Monoid]` are CPU scalar, native Mojo 1.1.0 structures.
Run `pixi run test-tree-queries` and `pixi run example-tree-paths`.

## Input, ownership and API

Input is a parent list or read-only span indexed by dense vertex IDs `[0,n)`. `-1` means root;
every other parent must be in `[0,n)`. Multiple roots and empty forests are
valid. Constructors reject invalid parents and all cycles, including self-loops.
A parent array explicitly chooses the roots and contains one parent per vertex;
conversion from an undirected graph must separately reject loops, duplicate
edges and cycles rather than silently discarding them.

All structures own snapshots, support independent deep copies, and expose no
mutable references. Only `HeavyLightDecomposition.forest()` returns a read-only
borrow. Inputs and other returned values are independent. Topology
is fixed for the lifetime of an index; reconstruct to change parents. Allocation
failure follows stdlib List behavior. Underscore fields must not be modified.
Invalid vertex IDs always raise, including every vertex query on an empty forest.

- `RootedForest`: `parent` (-1 at roots), `depth` (edge count), `root`,
  `position`, inverse `vertex_at`, and `subtree_range`. `len` is vertex count.
- `BinaryLiftingLCA`: `ancestor(v,k)` returns an optional kth ancestor; k=0
  returns v, negative k raises, and beyond-root distances return None.
  `lca(u,v)` returns None across components and v for `(v,v)`. For O(1)
  queries after an O(n+1) build use [LevelAncestor](level-ancestor.md) for
  ancestors and [EulerLCA](blue1/euler_lca.md) for common ancestors.
- `HeavyLightDecomposition`: `position`, `subtree_range`, `lca(u,v)` with
  the same results as `BinaryLiftingLCA`, `forest()`, which borrows the
  topology until the decomposition moves or ends (`.copy()` gives an
  independent snapshot), and `path_ranges(u,v)`. Each owned `PathRange` has a
  nonempty half-open `[start,end)` interval and `reverse` flag. Consume ranges
  in list order, descending within reversed ranges, to recover exactly the
  vertex path from u to v, endpoints included, with the LCA included once.
  Disconnected paths raise. A self-path has one vertex.
- `HeavyLightTree[M]`: constructor takes parents and one value per vertex ID;
  mismatched lengths raise. `get` copies a vertex value; `set` copies an
  assignment and rejects invalid IDs before mutation. `query_path` returns an
  ordered inclusive path aggregate; disconnected endpoints raise.
  `query_subtree` includes its root and follows heavy-first preorder. Roots
  are ordered by ID; the largest child subtree is visited first (ties by
  ascending ID), then other children in ascending ID. `len` is vertex count.

The aggregate policy is the existing SegmentTree `Monoid`: associative ordered
combine, two-sided identity, pure non-raising operations and independent value
copies. Commutativity is **not** required. Arithmetic and policy costs follow
that policy (e.g. IntSum requires representable intermediate sums). For edge
values or range updates, adapt the ranges explicitly; the aggregate wrapper in
this first scope provides vertex values and point assignment only.

## Correctness and bounds

CLRS *Introduction to Algorithms*, fourth edition, §10.3 (rooted-tree
representation) and §20.3 (DFS) provide the representation and traversal
foundation. Binary lifting and heavy-light decomposition are extensions here,
not algorithms attributed to those sections.

Each nonroot occurs in exactly one child list. Iterative traversal from roots
therefore visits every vertex once iff the parent relation is acyclic; vertices
on or descending from a parent cycle cannot be reached from a root. Requiring
n visits validates the forest in O(n+1). Reverse traversal computes subtree
sizes after every child. Explicit stacks avoid call-stack growth on chains.

Heavy-first DFS assigns contiguous intervals to every subtree. Choosing a
largest child makes each light child's size less than half its parent's size,
so a root path crosses O(log(n+1)) light edges. Splitting at chain heads produces
O(log(n+1)) ranges. Prefix/suffix accumulation preserves endpoint order.

Jump table entry `(j,v)` is the 2^j-th ancestor, or -1 when absent. Combining two
previous-level jumps establishes this invariant inductively. Equalize depths,
then lift both endpoints by decreasing powers that keep their ancestors
different; their next parents coincide at the LCA. Equal depths ensure a missing
ancestor cannot be selected on only one side.

| Operation | Worst-case time | Storage / temporary space |
|---|---|---|
| Forest/HLD build and copy | O(n+1) | O(n+1) |
| Forest accessors, HLD position/subtree range | O(1) | O(1) |
| HLD forest borrow | O(1) | O(1) |
| HLD LCA | O(log(n+1)) | O(1) |
| LCA build/copy | O(n log(n+1)+1) | O(n log(n+1)+1) |
| LCA / kth ancestor | O(log(n+1)) | O(1) |
| HLD path ranges | O(log(n+1)) | O(log(n+1)) output |
| Aggregate build/copy | O(n+1) | O(n+1) |
| Aggregate len/get | O(1) | O(1) value slots |
| Aggregate set / path query / subtree query | O(log(n+1)) | O(1) value slots |

Bounds assume constant-cost values, copies and monoid operations; strings in
tests deliberately exercise ownership and ordering but incur additional byte
costs. List appends have amortized constant growth cost; complete construction
and query bounds include their total growth work.

The aggregate keeps one binary search tree per heavy path, ordered by depth. A
vertex weighs one plus the sizes of its light subtrees. Laying the weights of a
path of total S end to end on (0,S] gives each vertex an interval. Its level is
the largest power of two that divides a point in the interval. Between two
points of equal power lies one of a higher power, so the vertex of highest
level is a unique root and both sides follow recursively. The root's exponent
is at most log2(S), and a vertex of weight w has an exponent of at least
⌊log2(w)⌋. A path of total S hangs below a vertex of weight above S. The climbs
of a whole root path therefore telescope to at most log2(n) steps, plus one
move for each of the O(log n) light edges. A stack builds all trees in O(n+1).

Each search node holds its subtree's aggregate in both directions, so no
inverse is assumed. A path query climbs from both endpoints and appends or
prepends one vertex and one search subtree per step. Assignment repairs one
search tree and one leaf of the preorder segment tree that answers subtree
queries. The topology alone also supports Fenwick range sums, as
the example demonstrates. No performance advantage is claimed.

## Validation and overlap

Durable tests compare every vertex pair against independent parent-walk paths
on chains, stars, deterministic branching forests, isolated vertices and
non-topologically numbered input. They check exact ordered ranges, LCA,
ancestors, subtree membership, sums/minima/owning string concatenation, point
assignments, copies, malformed input and a 50,000-vertex chain. Seeded updates on chains,
brooms, combs, binary trees and random forests compare composed affine maps in
path order, and the search trees are checked against the log2(n) step bound.

Inspected pinned 1.1.0 stdlib `collections/__init__.mojo`, `collections/list.mojo`
and `algorithm/__init__.mojo`: List and Optional supply storage/results; no
LCA/HLD export was identified. Existing library SegmentTree supplies aggregate
storage. See [references](references.md#static-forest-queries) for the exact
stdlib revision and deferred Boost comparison.
