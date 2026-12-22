# blue1 · Boost expansion

Work only on `astra/blue1` using AMD alias `blue1` and the locked Intel host.
Read the expansion working agreement and prompts/shared.md before starting.
Run all 32 IDs in order. Wave numbers are local milestones.

## Wave 1 · Packed storage

### B01 · Bit navigation

Extend DynamicBitSet with first and next set-bit search and sparse traversal. O(words+hits) total. Mask padding.

**Verify** — Boolean List enumeration. Empty, end sentinel, last-word padding, shifts and resize.

[Boost.dynamic_bitset · `dynamic_bitset.hpp`](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp)

### B02 · Bounded strings

Implement fixed-capacity byte strings with append, erase, slice and checked replacement. No heap storage for bytes. Bound shifted suffixes.

**Verify** — List of bytes and valid String cases. Zero capacity, exact fill, embedded NUL, aliases and failed growth.

[Boost.static_string · `static_string/static_string.hpp`](https://github.com/boostorg/static_string/blob/2ff9d3535e853f4913e85e7fea28f84b04ea5d81/include/boost/static_string/static_string.hpp)

### B03 · Double-ended vector

Contiguous sequence with front and back slack, indexed access and amortized constant end operations. Prove recentering policy.

**Verify** — Deque plus List snapshots. One-sided churn, oscillation, reserve and counted destruction.

[Boost.container · `container/devector.hpp`](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/devector.hpp)

### B04 · Stable sequence

Provide indexed access and stable element identity across insertion. Bound pointer shifts and explain safe handle invalidation on erase.

**Verify** — List of IDs and live-handle table. Growth, stale handles, deletion and reuse. Compare values and identity, never addresses.

[Boost.container · `container/stable_vector.hpp`](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/stable_vector.hpp)

## Wave 2 · Associative containers

### B05 · Flat multimap

Sorted duplicate keys with lower and upper ranks, range erasure and stable equivalent insertion order. O(log n) search and O(n) movement.

**Verify** — Sorted List of tagged records. All equal, equivalent distinct keys and bulk erase. Use flat_multimap.

[Boost.container · `container/flat_map.hpp`](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/flat_map.hpp)

### B06 · Hash multiset

Frequency-based insert, erase-one, erase-all and count. Expected constant point operations with explicit collision worst case.

**Verify** — Counter and expanded sorted keys. Constant hash, rehash and deleting absent values. Match unordered_multiset.

[Boost.unordered · `unordered/unordered_set.hpp`](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_set.hpp)

### B07 · Insertion-ordered index

Unique lookup plus insertion order, relocation to front or back and deletion. Expected constant point access. Reuse local index code where available.

**Verify** — Dict and List of IDs. Duplicate insertion, repeated relocation, rollback and stale handles. Compare both views.

[Boost.multi_index · `multi_index/sequenced_index.hpp`](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/sequenced_index.hpp)

### B08 · One-to-many relations

Unique left keys and repeated ordered right keys. Replace and remove atomically, reverse lookup in O(log n+k) or document tradeoff.

**Verify** — Pair List and two Dict views. Conflicts, one large reverse group and deletion. Compare sorted reverse matches.

[Boost.bimap · `bimap/multiset_of.hpp`](https://github.com/boostorg/bimap/blob/87f5f8105191fdd334cdfd20c680933f00ab2e24/include/boost/bimap/multiset_of.hpp)

## Wave 3 · Queues and sharing

### B09 · Ring views

Expose a ring as at most two read-only spans in logical order, plus explicit linearization. O(1) split and O(n) linearization. Reuse the local ring if present.

**Verify** — Deque concatenation and Boost array_one and array_two. Zero capacity, wrap and nontrivial payloads. Compare concatenated contents.

[Boost.circular_buffer · `circular_buffer.hpp`](https://github.com/boostorg/circular_buffer/blob/6b36a49b8dd625c77501e71f20bc1bc1189a917d/include/boost/circular_buffer.hpp)

### B10 · Mutable heap handles

Add checked handles, key changes and arbitrary removal with logarithmic repair at fixed arity. Define generations and owner boundaries.

**Verify** — Linear minimum model and position invariant. Stale and foreign handles, root deletion, ties and both key directions.

[Boost.heap · `heap/d_ary_heap.hpp`](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp)

### B11 · String interning

Provide an explicit owning pool with immutable values and pool-scoped IDs. Expected lookup linear in key length. State retention policy.

**Verify** — Dict of canonical values. Duplicates, collisions, source mutation and different pools. Compare equivalence classes only.

[Boost.flyweight · `flyweight.hpp`](https://github.com/boostorg/flyweight/blob/fcd6671d978652a7debe9e2530021b047d50ae41/include/boost/flyweight.hpp)

### B12 · Bloom membership

Fixed-memory insert, query and clear with explicit probe count and seed. Bound work in probes and track occupancy.

**Verify** — Set for no false negatives and deterministic nonmember trials. Match Boost layout and hash before comparing bits, otherwise report rates separately.

[Boost.bloom · `bloom/filter.hpp`](https://github.com/boostorg/bloom/blob/0909b9955e2dc02a0356351a2dfb567d4d5af772/include/boost/bloom/filter.hpp)

## Wave 4 · Graph foundations

### B13 · Undirected components

Label a disconnected undirected graph in O(V+E), including isolates. Validate reciprocal edge policy.

**Verify** — DisjointSet and reachability. Permuted labels, loops and repeated edges. Compare component partitions.

[Boost.graph · `graph/connected_components.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp)

### B14 · Bipartiteness

Return a two-coloring or odd-cycle certificate across every component in O(V+E).

**Verify** — Exhaust binary colorings of small graphs. Validate every edge or witness, including loops. Compare decisions.

[Boost.graph · `graph/bipartite.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bipartite.hpp)

### B15 · DAG paths

Single-source paths in O(V+E) with signed weights, checked addition, explicit unreachable state and cycle handling.

**Verify** — Bellman–Ford and path enumeration. Negative edges, isolated source, parallel edges and overflow. Compare distances and validate witnesses.

[Boost.graph · `graph/dag_shortest_paths.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dag_shortest_paths.hpp)

### B16 · Prim forests

Build a forest over undirected weighted components with an indexed queue. O((V+E) log(V+1)). Define parallel edges and ties.

**Verify** — Existing Kruskal and tiny spanning subsets. Validate acyclicity and totals. Run Boost per component on its common weight domain.

[Boost.graph · `graph/prim_minimum_spanning_tree.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/prim_minimum_spanning_tree.hpp)

## Wave 5 · Intervals and binning

### B17 · Split interval sets

Retain insertion boundaries across overlaps, unlike joined IntervalSet. Use half-open integral ranges. Account for splits and output size.

**Verify** — Dense occupancy and endpoint ledger. Touching, nested, empty and deleted ranges. Compare every segment.

[Boost.icl · `icl/split_interval_set.hpp`](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/split_interval_set.hpp)

### B18 · Split interval maps

Maintain segmented additive integer values with explicit neutral-element absorption. Target linear sweeps over sorted segments.

**Verify** — Dense point sums and boundary ledger. Cancellation, coincident events and clipping. Compare segmentation and values.

[Boost.icl · `icl/split_interval_map.hpp`](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/split_interval_map.hpp)

### B19 · Variable-axis histogram

Validate strictly increasing finite edges. Classify in O(log B) and count flow bins. Reuse regular histogram storage only if available.

**Verify** — Counter over an independent linear walk. Exact and neighboring floats, invalid axes and flow conservation.

[Boost.histogram · `histogram/axis/variable.hpp`](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/variable.hpp)

### B20 · Category histogram

Count fixed ordered labels with a defined unknown bin and compatible merge. State lookup cost and storage in categories.

**Verify** — Dict plus ordered label List. Repeated and missing labels, empty axes, merge rejection and total conservation.

[Boost.histogram · `histogram/axis/category.hpp`](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/category.hpp)

## Wave 6 · Graph structure

### B21 · Blocks and cut vertices

Iterative low-link traversal producing blocks, bridges and articulation vertices in O(V+E). State edge-ID and multigraph rules.

**Verify** — Remove one vertex or edge then recount components. Root exceptions, cycles and parallel edges. Compare simple graphs by edge partitions.

[Boost.graph · `graph/biconnected_components.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/biconnected_components.hpp)

### B22 · Transitive closure

Build reachability rows with explicit positive-length versus reflexive semantics. Bound work and quadratic output space. Explore bitset unions.

**Verify** — BFS from each source. SCCs, self-loops, isolates and word tails. Compare all ordered pairs.

[Boost.graph · `graph/transitive_closure.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/transitive_closure.hpp)

### B23 · DAG transitive reduction

Reject cycles, remove redundant arcs and preserve reachability. Start with O(E(V+E)) deletion tests and evaluate a topological bitset pass.

**Verify** — Independent BFS closure before and after. Remove each retained edge to check minimality. Normalize vertex mapping.

[Boost.graph · `graph/transitive_reduction.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/transitive_reduction.hpp)

### B24 · Sparse all-pairs paths

Johnson reweighting with negative-cycle detection, checked arithmetic and unreachable states. Bound one Bellman–Ford and V heap searches.

**Verify** — Floyd–Warshall and feasible potentials. Negative but cycle-free inputs, disconnected negative cycles and extreme weights.

[Boost.graph · `graph/johnson_all_pairs_shortest.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/johnson_all_pairs_shortest.hpp)

## Wave 7 · Planar geometry

### B25 · Convex hull

Compute a 2D Cartesian hull in O(n log n). State exact bounded coordinate range, winding and collinear policy.

**Verify** — Exhaust supporting lines on small sets. Repeats, collinear and one-point inputs. Normalize ring closure and rotation.

[Boost.geometry · `geometry/algorithms/convex_hull.hpp`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/convex_hull.hpp)

### B26 · Point in polygon

Classify inside, outside and boundary for simple rings with holes. Linear work and constant query scratch.

**Verify** — Independent crossing count and grid fixtures. Vertices, horizontal edges and holes. Pair Boost within with covered_by.

[Boost.geometry · `geometry/algorithms/within.hpp`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/within.hpp)

### B27 · Segment intersections

Classify closed segment pairs as disjoint, point or overlap in constant work. Specify exact predicate range and coordinate representation.

**Verify** — Small-grid orientation and rational line equations. Zero length, reversed endpoints and shared collinear parts. Normalize outputs.

[Boost.geometry · `geometry/algorithms/intersection.hpp`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersection.hpp)

### B28 · Rectangle union

Compute exact area of axis-aligned rectangle unions with a sweep and compressed coordinates. Target O(n log n) time and O(n) storage.

**Verify** — Unit-cell Set and inclusion-exclusion on tiny inputs. Touching, duplicate, nested and empty rectangles. Check overflow.

[Boost.polygon · `polygon/polygon_set_data.hpp`](https://github.com/boostorg/polygon/blob/ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04/include/boost/polygon/polygon_set_data.hpp)

## Wave 8 · Advanced graph and spatial queries

### B29 · Global minimum cut

Weighted undirected cut with nonnegative capacities and a partition witness. Start with O(V³) dense contraction. Define disconnected behavior.

**Verify** — Exhaust nontrivial subsets. Recompute crossing sums, zero weights and ties. Compare connected graphs by value.

[Boost.graph · `graph/stoer_wagner_min_cut.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/stoer_wagner_min_cut.hpp)

### B30 · General matching

Maximum cardinality matching in general undirected graphs. Handle odd blossoms and bound augmenting searches. Target O(V³) for simple graphs.

**Verify** — Subset DP or exhaustive pairing. Nested odd cycles, exposed vertices and disconnected graphs. Validate disjoint edges and compare cardinality.

[Boost.graph · `graph/max_cardinality_matching.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/max_cardinality_matching.hpp)

### B31 · Betweenness centrality

Unweighted Brandes vertex scores, O(V(V+E)) work with explicit normalization, count range and disconnected policy.

**Verify** — Enumerate shortest paths on tiny graphs. Diamonds, stars and isolates. Align directedness and use justified float tolerances.

[Boost.graph · `graph/betweenness_centrality.hpp`](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/betweenness_centrality.hpp)

### B32 · Packed spatial construction

Bulk-load closed boxes into the local R-tree. Target O(n log n) construction. Preserve dynamic updates and verify occupancy and covering invariants.

**Verify** — Linear scan and incremental tree. Duplicates, degenerate boxes, capacities around split boundaries and deletes after build. Compare sorted query IDs.

[Boost.geometry · `geometry/index/rtree.hpp`](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp)
