# Kiln (mojo-datastructures)

A CPU-first, pure Mojo **1.3.0** library of data structures and algorithms that
supplement the standard library. Inspired by Boost, with two tracks: dependable
common structures with documented complexity, and measured SIMD implementations.
CLRS guides the algorithmic foundation; Boost C++ is the sole external
implementation design and comparison target for now.

See the [Kiln project map](docs/kiln.md) for the proposed module split and
priorities against Boost HEAD. The [two-session launch guide](prompts/README.md)
covers the original Astra worktrees. The Horizon indexes cover
[blue0 algorithms and numerics](docs/horizon.md#components) and
[blue1 structures and graph algorithms](docs/blue1/horizon.md). See the
[blue1 verification table](docs/blue1/horizon_status.md) for CPU coverage.
Existing imports use `datastructures`.

[Inclusive and exclusive scans](docs/scan.md) share the range-query monoid
policies. Run `pixi run example-scan` to turn batch lengths into offsets.

[Stable integer sorting](docs/integer-sort.md) handles UInt32 and Int32 keys.
Run `pixi run example-integer-sort` for a projected record example.

[RunningStats](docs/statistics.md) tracks mean and variance in constant space.
Run `pixi run example-statistics` for a solver that summarizes every evaluation.

[Sorted span searches](docs/bounds.md) return lower, upper and equal-range
offsets. Run `pixi run example-bounds` to find events by timestamp.

[Order statistics and smallest-k selection](docs/selection.md) work in place.
Run `pixi run example-selection` for the fastest ten of a million samples.

[Sorted set operations](docs/sorted-sets.md) preserve duplicate counts.
Run `pixi run example-sorted-sets` for postings and event reconciliation.

[Horspool byte search](docs/horspool.md) falls back to KMP on long near misses.
Run `pixi run example-horspool` for binary and UTF-8 searches.

[Checked binary fields](docs/endian.md) support both byte orders and 24-bit values.
Run `pixi run example-endian` to update a length-prefixed record.

[`RegularHistogram`](docs/histogram.md) counts Float64 readings with checked
UInt64 bins, explicit flows and scalar or SIMD bulk fills. Run
`pixi run example-histogram` to convert frequencies into group offsets.

`cma_es` adds seeded, unconstrained full-covariance continuous minimization,
with adaptive step size, strict evaluation budgets and owned best results.
See the [contract](docs/cma-es.md) and run `pixi run example-cma-es`.

`ByteTrie[T]` adds uncompressed byte-keyed storage, exact lookup, erase,
lexicographic prefix enumeration and longest-prefix matching. See the
[contract](docs/byte-trie.md), `pixi run example-byte-trie` and
`pixi run test-byte-trie`.

`RoaringBitmap` adds compressed UInt32 membership with sparse array and dense
bitmap containers, insertion/removal, union, intersection, and sorted snapshots.
See the [contract](docs/roaring-bitmap.md) and run
`pixi run example-roaring-bitmap` or `pixi run test-roaring-bitmap`.

`lbfgs` adds unconstrained gradient-based minimization with limited-memory
updates, a strong-Wolfe line search and explicit failure statuses. Supply a
value and gradient through `DifferentiableObjective`; see the
[contract](docs/lbfgs.md) and run `pixi run example-lbfgs`.

`differential_evolution` adds seeded, bounded continuous minimization with
classical DE/rand/1/bin, a strict objective-evaluation budget, specialized
objective types, and owned results. See the [contract](docs/differential-evolution.md)
and run `pixi run example-differential-evolution` for parameter fitting.

`bayesian_optimization` adds budgeted expensive-objective minimization using a
small dense Gaussian process, fixed kernel parameters, expected improvement,
and DE acquisition search. The GP and EI are also reusable independently. See
the [contract](docs/bayesian-optimization.md) and run
`pixi run example-bayesian-optimization`.

`binary_genetic_algorithm` adds seeded subset optimization over DynamicBitSet
with tournament selection, crossover, mutation and elitism. See the
[contract](docs/binary-genetic-algorithm.md) and run
`pixi run example-subset-selection`.

`simulated_annealing` adds seeded minimization over generic candidates and
user-defined neighborhoods, with geometric cooling and a strict evaluation
budget. See the [contract](docs/simulated-annealing.md) and run
`pixi run example-simulated-annealing` for a job-permutation example.

`PriorityQueue[T,before]` adds custom priority ordering over stdlib `BinaryHeap`;
`BoundedQueue[T]` adds fixed-capacity, rejecting FIFO semantics over stdlib
`Deque`. Their [contracts](docs/queue-adapters.md) explain the stdlib overlap
and storage guarantees. Use stdlib directly for ordinary max-heaps and evicting
bounded deques. Run `pixi run example-queue-adapters`.

[`CircularBuffer[T]`](docs/circular-buffer.md) maintains a rolling history.
Append from either end to recover an evicted value, or borrow the history
as two ordered spans. Run `pixi run example-circular-buffer`.

`LazySegmentTree[A]` supports composable range updates and ordered range queries
in O(log(n+1)); `IntAffineSum` supplies addition, assignment, and scaling.
`SparseTable[M]` provides O(1) static range queries for idempotent monoids, with
O(n log(n+1)) preprocessing/storage. See [contracts](docs/range-queries.md),
`pixi run example-range-updates`, and `pixi run example-static-ranges`.

`FlatSet[T]` and `FlatMap[K,V]` provide sorted owning flat collections with
O(log(n+1)) lookup and O(n+1) worst-case insertion/removal. Duplicate keys
preserve the original representative; queries return owned copies. See the
[contract and validation](docs/flat-containers.md), and run
`pixi run example-flat-containers` or `pixi run test-flat-containers`.

This is an initial foundation, not a complete Boost equivalent. The first
implementation is `DisjointSet`: union by size with iterative path compression,
O(n) storage, and O(α(n)) amortized merge/connectivity/size operations. Invalid
IDs raise errors; connectivity queries mutate storage to compress paths.

`BinarySearchTree[T]` provides a generic, unbalanced ordered set: insert, remove,
membership, extrema, and sorted snapshots. Queries/removal take O(h), which can
be O(n); insertion also has amortized buffer-growth costs. See its
[contract and validation](docs/binary-search-tree.md), including a passing
Boost.Intrusive comparison. No performance comparison has been measured yet.

`SplayTree[T]` provides a self-adjusting ordered set with mutating `contains()`
queries. Accesses, insertions, and removals take amortized O(log(n+1)) time,
with O(n+1) worst cases. See its [contract and validation](docs/splay-tree.md).
Run `pixi run test-splay-tree` or `pixi run example-splay-tree`.

`ScapegoatTree[T]` provides read-only ordered lookup with occasional subtree
rebuilding: O(log(n+1)) worst-case lookup and amortized updates, with O(n+1)
worst-case updates. See its [contract and validation](docs/scapegoat-tree.md).
Run `pixi run test-scapegoat-tree` or `pixi run example-scapegoat-tree`.

`Treap[T]` provides an owning ordered set with deterministic seeded priorities,
read-only lookup and iterative rotations. Worst-case operations are O(n+1);
expected logarithmic tree work requires random-priority assumptions. See the
[contract and Boost validation](docs/treap.md). Run `pixi run test-treap` or
`pixi run example-treap`.

`RedBlackTree[T]` provides the same ordered-set API with guaranteed logarithmic
height. Lookup, insertion, and removal take O(log(n+1)) assuming constant-time
key operations and single-node allocation/free. Individually allocated nodes
avoid whole-buffer growth. See its [contract and validation](docs/red-black-tree.md).

`OrderedMap[K,V]` and `OrderedMultiSet[T]` reuse red-black balancing for
logarithmic lookup and single-element updates. Map replacement preserves the
original equivalent key; multiset stores every payload and removes equivalents
in insertion order. Bounds and sorted snapshots return copies. See their
[contracts and validation](docs/ordered-map-multiset.md), including
output-sensitive counting and repeated-removal bounds. Run
`pixi run test-ordered-collections` or `pixi run example-ordered-collections`.

`OrderStatisticTree[T]` adds zero-based `select(k)` and lower-bound `rank(key)`
to the owning red-black ordered-set API. Queries and updates take worst-case
O(log(n+1)); storage is O(n). See its [contract and validation](docs/order-statistic-tree.md).
Run `pixi run example-order-statistic-tree` or `pixi run test-order-statistic-tree`.

`BTree[T, t]` provides the same owning ordered-set API with compile-time minimum
degree `t >= 2`. It stores keys in internal nodes and leaves. Operations visit
O(1 + log_t(n+1)) nodes and use O(t(1 + log_t(n+1))) comparisons/shifts; allocation
and key-copy costs are accounted for separately. See its
[contract and validation](docs/b-tree.md).

`BallTree[D, leaf_capacity]` owns a static Float64 point snapshot and provides
nearest, k-nearest, and radius queries with stable input IDs. Its explicitly
[documented upper-distance contract](docs/ball-tree.md) determines radius
boundaries; returned distances are outward-rounded, not correctly rounded norms.
Queries can visit every point. Compile consumers with `--fp-mode contract=off`.

`RTree[T,D,capacity=16]` owns dynamic closed boxes and generic payloads, with
stable IDs, quadratic splits, deletion, intersection and exact nearest-box
queries. Run `pixi run example-rtree-nearest` for `nearest` and `knn`. It passes
native model/invariant tests and a pinned Boost.Geometry comparison. See its
[contract and limits](docs/r-tree.md); run `pixi run example-r-tree`.

`AVLTree[T]` provides owning ordered keys, worst-case logarithmic updates,
nonmutating lookup, and lower/upper bounds. See its [contract](docs/avl-tree.md)
and run `pixi run example-avl-tree`. Splay and scapegoat are also implemented;
treap remains planned.

`FenwickTree[dtype]` provides fixed-size prefix sums and dense frequency tables
with signed integer arithmetic. Build, copy, reset and snapshots take O(n);
point updates and range queries take O(log(n+1)). See its
[contract and validation](docs/fenwick-tree.md) for half-open ranges and wrapping
arithmetic semantics.

`SegmentTree[M]` provides configurable ordered range aggregates through a
compile-time monoid policy. Build, copy, reset, and storage take O(n); point
replacement and range queries take O(log(n+1)); get and whole-range aggregation
take O(1), assuming constant-cost values and policy operations. See its
[contract and validation](docs/iterative-segment-tree.md). Run
`pixi run example-segment-tree` or `pixi run test-segment-tree`.

`DynamicBitSet` provides runtime-sized dense membership with O(1) bit access
and O(ceil(n/64)) bulk Boolean operations, shifts, and cardinality. See its
[contract and validation](docs/dynamic-bitset.md), including a passing
Boost.DynamicBitset comparison. Run `pixi run example-dynamic-bitset` or
`pixi run test-dynamic-bitset`.

Bitset Boolean operations and cardinality now have opt-in compile-time SIMD
widths: e.g. `count[4]()` and `bit_and[4](other)`. Defaults retain scalar paths.
`intersection_count(other)` counts common bits without allocating a result.
See [the SIMD benchmark and its limits](docs/dynamic-bitset-simd.md); build the
native driver with `pixi run benchmark-dynamic-bitset-build`.

`AdjacencyListGraph` provides fixed-vertex directed multigraph storage with
amortized O(1) insertion and nonallocating neighbor views. `CSRGraph` owns an
immutable O(V+E) snapshot that preserves outgoing insertion order. See the
[API, invariants, and validation](docs/graph-storage.md). Run
`pixi run test-graph` or the BFS example with `pixi run example-graph`.

`breadth_first_search` returns unweighted distances and parents;
`depth_first_search` returns a complete iterative forest with discovery/finish
order and cycle detection. `topological_order` returns a deterministic DAG
ordering or raises on a cycle. All support both graph types in O(V+E+1) time
and O(V+1) output/auxiliary storage. See [contracts](docs/graph-algorithms.md);
run `pixi run test-graph-algorithms` or `pixi run example-graph-traversal`.

`HashMap[K,V]` and `HashSet[K]` provide owning scalar linear-probing
containers with replacement, lookup, deletion, reserve, independent copies, and
owned snapshots. Expected O(1) lookup/removal and amortized insertion require
well-distributed hashing; tombstones and adversarial worst cases are detailed
in the [contract and validation](docs/scalar-hash-containers.md). Run
`pixi run example-hash-containers`.

[`MultiIndex[Job]`](docs/multi-index.md) owns records once, finds them by
unique ID and walks half-open priority ranges in order. Change either key
with checked replacement. Run `pixi run example-multi-index`.

[`BiMap[L,R]`](docs/bimap.md) gives each key one partner and rejects
conflicting insertions or renames. Run
`pixi run example-bimap` to look up names and IDs.

`IntervalSet[T]` joins half-open coverage and supports union, intersection,
difference, and symmetric difference. `IntervalMap[T,P]` combines overlapping
values, splits on assignment/erasure, and joins equal neighbors; its default
policy sums integer contributions and removes zero-valued segments. Both use
sorted scalar storage with O(log(s+1)) point lookup and O(s+1) range mutation.
See [interval algebra](docs/interval-algebra.md) and run
`pixi run example-interval-algebra`.

`DAryHeap`, `BinomialHeap`, `FibonacciHeap`, `PairingHeap`, and `SkewHeap`
provide scalar owning priority queues with compile-time ordering, independent
copies, and donor-emptying merge. Fibonacci exposes the non-addressable subset;
node-heap arena transfer makes public merge linear in donor retained storage,
plus algorithm and growth costs. See [heap contracts](docs/heaps.md).
Run `pixi run test-heaps` or `pixi run example-heaps`.

```sh
pixi install --locked
pixi run test
pixi run example
pixi run build
```

Run the BST example alone with `pixi run example-bst` and its tests with
`pixi run test-bst`.
For the B-tree, use `pixi run example-btree`, `pixi run test-btree`, and
`pixi run test-btree-owned`.
For the balanced tree, use `pixi run example-rbtree` and `pixi run test-rbtree`.
For prefix sums, use `pixi run example-fenwick-tree` and `pixi run test-fenwick-tree`.
For spatial queries, use `pixi run example-ball-tree` and `pixi run test-ball-tree`.

```mojo
from datastructures import DisjointSet

def main() raises:
    var sets = DisjointSet(5)
    _ = sets.merge(0, 4)
    print(sets.same(0, 4))
```

Run consumers with `pixi run mojo run -I src your_program.mojo`. The build task
precompiles `build/datastructures.mojoc` for this compiler version. The initial
Pixi environment targets Linux x86-64; other platforms have not been validated.

See the [research and roadmap](docs/roadmap.md) for stdlib gaps, common structures,
SIMD candidates, and complexity targets; [references](docs/references.md) for
pinned comparison sources; and [AGENTS.md](AGENTS.md) for development rules.

Upstream sources live in `sources/`, scratch work in `experiments/`, and profiling
outputs in `profiling/`. These directories are gitignored and unnecessary for
building or testing the library. The library has no Python, C++, or Rust runtime
dependency. Pixi manages the compiler/toolchain.

Indexed scheduling: `IndexedPriorityQueue[T]` supports dense IDs, priority changes,
removal, and deterministic minimum extraction. See [the contract](docs/indexed-priority-queue.md)
and run `pixi run example-indexed-priority-queue`.

Closed interval scheduling: `IntervalOverlapTree[T]` preserves duplicate records
and supports removal by stable ID. See [the contract](docs/interval-overlap-tree.md)
and run `pixi run example-interval-overlap-tree`.

`dijkstra(V, edges, source)` computes directed shortest paths with nonnegative
Int64 weights. `kruskal(V, edges)` returns an undirected minimum spanning forest,
including disconnected graphs and negative weights. Both use `WeightedEdge`
records, return owned results, and check numeric overflow. See the
[contracts and validation](docs/weighted-graph-algorithms.md), and run
`pixi run example-weighted-paths` or `pixi run test-weighted-graph-algorithms`.

`astar(V, edges, source, goal)` finds one checked shortest path and preserves
parallel edge IDs. Pass a consistent heuristic as a fifth argument. See the
[A* contract](docs/astar.md) and run `pixi run example-astar`.

`bellman_ford(V, edges, source)` adds signed Int64 shortest paths and an explicit
source-reachable negative-cycle flag. Its owned result separates reachability
from distance values. See the [contract](docs/weighted-graph-algorithms.md#bellmanford)
and run `pixi run example-bellman-ford` or `pixi run test-bellman-ford`.

`strongly_connected_components(graph)` returns component membership and a
deduplicated condensation DAG with topologically ordered IDs in O(V+E+1).
`TwoSAT(N)` accepts signed one-based literals through `add_clause(a,b)` and
returns an assignment or `None` in O(N+C+1). See the [contract](docs/scc-two-sat.md)
and run `pixi run example-scc-two-sat` or `pixi run test-scc-two-sat`.

`max_flow(V, edges, source, sink)` computes exact Int64 maximum flow and a
minimum-cut certificate using scalar Edmonds–Karp. Results include per-edge flows,
paired residual arcs and the source-side partition. See the
[contract](docs/maximum-flow.md), and run `pixi run example-network-flow` or
`pixi run test-maximum-flow`.

`min_cost_flow(V, edges, source, sink, flow_limit=...)` adds minimum costs
and optional flow limits with nonnegative Int64 `CostEdge` capacities/costs.
It returns owned per-edge flows and paired residual arcs, using successive
shortest paths with potentials and checked result arithmetic. See the
[contract](docs/minimum-cost-flow.md), `pixi run example-minimum-cost-flow`,
and `pixi run test-minimum-cost-flow`.

`nsga_iii` adds scalar fixed-reference many-objective selection using the
`NSGAProblem` genome/variation interface. `nsga_iii_select` exposes survivor
indices independently. See [normalization, niching, and limits](docs/nsga-iii.md);
run `pixi run test-nsga-iii` and `pixi run example-nsga-iii`.

`compact_genetic_algorithm` adds a scalar estimation-of-distribution minimizer
for bitsets, with an explicit seed, exact evaluation budget and an owned
probability-model snapshot. For dimension D it uses O(D+1) storage without
an explicit population. See [the contract](docs/compact-genetic-algorithm.md); run
`pixi run test-compact-genetic-algorithm` or
`pixi run example-compact-genetic-algorithm`.

NEAT network genomes and operators are available separately from selection:
shared innovations, structural mutations, homologous crossover, compatibility
and species grouping, plus synchronous recurrent execution. See the
[NEAT contract](docs/neat.md); `pixi run example-neat` combines genome variation
with NSGA-II. Species-based reproduction scheduling remains separate.

MAP-Elites adds a generic behavioral grid archive and seeded quality-diversity
search. It retains the best candidate in each occupied cell, supports maximizing
or minimizing fitness, and samples parents uniformly across occupied cells.
Run `pixi run example-map-elites-neat` to evolve structurally varying NEAT
networks grouped by their responses to two inputs. See the
[MAP-Elites API and bounds](docs/map-elites.md); run `pixi run test-map-elites`
for archive, independent-model, and NEAT integration tests.

Expression-tree **genetic programming** supports symbolic regression with
seeded evolution, subtree crossover/mutation and bounded tree growth.
See the [API contract](docs/genetic-programming.md) and run
`pixi run example-symbolic-regression` (`pixi run test-genetic-programming`
for its native tests).

`moea_d` adds scalar multiobjective optimization through Tchebycheff decomposition
and neighboring subproblems, using the same `NSGAProblem` genome/variation
interface. See [contracts and numerical limits](docs/moea-d.md);
run `pixi run test-moea-d` and `pixi run example-moea-d`.

`monte_carlo_tree_search` adds bounded, seeded UCT for deterministic sequential
planning and two-player games, with generic state/action types and max/min turns.
See the [contract](docs/monte-carlo-tree-search.md); run `pixi run test-mcts`
and `pixi run example-take-away` for a game-search example.

`KMPPattern[T]` and `KMPStringPattern` provide reusable compiled sequence/UTF-8
matching, including overlapping matches and explicit empty-pattern semantics.
See the [KMP contract](docs/kmp.md); run `pixi run example-kmp`.

`BinaryLiftingLCA` and `HeavyLightDecomposition` add validated static forest
queries. `HeavyLightTree[M]` supports ordered path/subtree aggregates and point
assignment using SegmentTree; decomposition ranges also work with FenwickTree.
See the [contract](docs/tree-queries.md), `pixi run test-tree-queries`, and
`pixi run example-tree-paths`.

`RollbackDisjointSet` adds reversible connectivity with union by size,
read-only queries, snapshots and rollback. See [the contract](docs/rollback-disjoint-set.md)
and run `pixi run example-rollback-dsu` or `pixi run test-rollback-dsu`.

`hopcroft_karp(left_count, right_count, edges)` returns maximum bipartite
matching pairs, mate arrays and a minimum vertex cover using separate dense
partition IDs. Worst-case O((V+E) sqrt(V)+1) time and O(V+E+1) storage. See the
[contract](docs/bipartite-matching.md), `pixi run test-bipartite-matching`,
and `pixi run example-job-assignment`.

`floyd_warshall` builds all-pairs signed distance tables with separate reachability,
path reconstruction and explicit global negative-cycle behavior. See the
[contract](docs/floyd-warshall.md); run `pixi run test-floyd-warshall` or
`pixi run example-floyd-warshall`.

`SmallVector[T,N]` provides owning inline storage with heap spill, checked
indexing, amortized append, and move-only element support. See the
[contract](docs/small-vector.md), or run `pixi run example-small-vector`.

[`StaticVector[T,N]`](docs/static-vector.md) keeps a fixed inline capacity,
supports insertion and indexed removal, and returns a rejected value from
`try_append`. Run `pixi run example-static-vector`.
