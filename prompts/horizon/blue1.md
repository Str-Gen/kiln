# blue1 · D01–D128

Active on `astra/blue1`. Read the [scope, review rules and comparison limits](README.md) first.
The reuse column names starting points. A dash means no special dependency.
**Pure Mojo throughout.** Implement the algorithms, storage, examples, tests and
maintained benchmarks in Mojo. No Boost wrappers, foreign calls or linked C++
implementations. See the [native acceptance checks](README.md#pure-mojo-contract).
The rightmost column is for isolated external comparisons only. “Partial” covers
a subset or a model of the result. “Deferred” leaves external comparison open.

## Wave 1 · Cache policies

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D01 | Capacity-bounded LRU cache with expected O(1) lookup, refresh and eviction | Replay all short traces against a List, including zero capacity and repeated updates | B07 | [multi_index/sequenced_index](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/sequenced_index.hpp) |
| D02 | Weighted LRU with checked accounting and returned eviction records | Compare a byte-budget model after multi-evictions, overweight rejection and replacement | D01 | [multi_index/sequenced_index](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/sequenced_index.hpp) |
| D03 | Expiry index with a caller-supplied monotone clock and O(log n) rescheduling | Compare full scans after cancellation, equal deadlines and repeated refreshes | B10 | [heap/d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp) |
| D04 | Least-frequently-used cache with deterministic age ties and O(log n) updates | Replay skewed accesses against a count-and-time Dict with overflow injection | — | [multi_index/composite_key](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/composite_key.hpp) |

## Wave 2 · Ordered indexes

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D05 | Ranked multimap with duplicate-stable rank, select and range counts in O(log n) | Compare sorted key and insertion-serial pairs after every update | B05 | [multi_index/ranked_index](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/ranked_index.hpp) |
| D06 | Two-field lexicographic index with prefix windows in O(log n + hits) lookup | Compare filtered sorted Lists for equal first fields and open-ended bounds | — | [multi_index/composite_key](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/composite_key.hpp) |
| D07 | Random-access secondary order over uniquely keyed records with explicit relocation costs | Check inverse locations and stable record identity through arbitrary permutations | B07 | [multi_index/random_access_index](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/random_access_index.hpp) |
| D08 | Transactional bulk replacement across unique and ordered indexes | Generate key swaps, cycles and conflicting batches and compare snapshots on failure | original 06 | [multi_index/ordered_index](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index/ordered_index.hpp) |

## Wave 3 · Collection updates

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D09 | Stable multiset bulk construction from sorted runs in O(n) comparisons | Compare expanded order, duplicate counts and unsorted-input rejection | — | [container/flat_set](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/flat_set.hpp) |
| D10 | Flat-map batch upsert by merging an ordered change set in O(n + changes) | Compare sequential Dict updates and collision policy for repeated changes | — | [container/flat_map](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/flat_map.hpp) |
| D11 | Node transfer between ordered maps with explicit ownership on conflicts | Check source and destination against two Dicts and instrument payload copies | — | [container/node_handle](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/node_handle.hpp) |
| D12 | Hash-map retain and compaction in one scan plus rebuild | Compare filtered Dicts and inspect tombstones, capacity and retained payload identity | — | [unordered/unordered_flat_map](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_flat_map.hpp) |

## Wave 4 · Packed bits

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D13 | Rank directory over immutable bits with O(1) prefix counts after linear setup | Compare every prefix to Bool Lists around 64-bit and directory boundaries | — | [dynamic_bitset](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp) |
| D14 | Select the kth set or clear bit via binary search on rank samples | Enumerate positions on sparse, dense and tail-heavy inputs and check rank inversion | D13 | [dynamic_bitset](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp) |
| D15 | In-place half-open range set, clear and toggle in O(1 + touched words) | Exhaust endpoints, empty ranges and overlapping edits against a Bool List | — | [dynamic_bitset](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp) |
| D16 | Portable bit-block import and export with checked tail padding and explicit bit order | Round-trip hand-written words and reject malformed lengths before mutation | — | [dynamic_bitset](https://github.com/boostorg/dynamic_bitset/blob/6e5931fef13f0da404c5066918ce89e4736b8842/include/boost/dynamic_bitset.hpp) |

## Wave 5 · Frequency tables

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D17 | Bounded integer axis with direct O(1) indexing and separate flow bins | Compare Counter totals across signed limits, endpoints and invalid axis lengths | — | [histogram/axis/integer](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/integer.hpp) |
| D18 | Weighted bin sums and squared weights with merge compatibility checks | Compare per-bin sample Lists, negative weights and nonfinite rejection | B19 | [histogram/accumulators/weighted_sum](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/accumulators/weighted_sum.hpp) |
| D19 | Per-bin profile mean and variance with mergeable state | Compare two-pass bucket statistics for singleton, empty and large-offset data | D18 | [histogram/accumulators/mean](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/accumulators/mean.hpp) |
| D20 | Rebin consecutive regular bins with explicit remainder and flow policies | Compare refilling raw samples and verify total conservation at each factor | original 02 | [histogram/algorithm/reduce](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/reduce.hpp) |

## Wave 6 · Multidimensional histograms

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D21 | Checked dense two-axis counts with explicit row-major flow slots | Compare tuple-key Dicts at bin corners and test shape product overflow | — | [histogram/histogram](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/histogram.hpp) |
| D22 | Sparse two-axis counts with zero removal and occupied-bin iteration | Compare dense results on small grids and measure live slots on huge sparse domains | D21 | [histogram/storage_adaptor](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/storage_adaptor.hpp) |
| D23 | Project a two-axis histogram onto either axis with selectable flow inclusion | Compare independent one-axis refills and verify marginal totals | D21 | [histogram/algorithm/project](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/project.hpp) |
| D24 | Crop and coarsen two-dimensional bins with a defined excluded-mass policy | Compare raw resampling and conservation for asymmetric factors and partial bins | D21, D23 | [histogram/algorithm/reduce](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/reduce.hpp) |

## Wave 7 · Graph storage and traversal

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D25 | Construct CSR directly from unsorted arc pairs in O(V+E), preserving row order | Compare adjacency lists, isolates, loops and invalid endpoints before allocation | — | [graph/compressed_sparse_row_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/compressed_sparse_row_graph.hpp) |
| D26 | Transpose directed graphs with original edge positions in O(V+E) | Check double reversal and parallel edge identities against sorted triples | D25 | [graph/transpose_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/transpose_graph.hpp) |
| D27 | Multi-source BFS with deterministic source ownership and parent witnesses | Compare separate BFS runs for tied, repeated and unreachable sources | — | [graph/breadth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp) |
| D28 | Iterative DFS event stream with discovery, finish and edge classes in O(V+E) | Compare recursive traces on tiny graphs and verify nesting on very deep paths | — | [graph/depth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/depth_first_search.hpp) |

## Wave 8 · Connectivity over time

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D29 | Incremental undirected connectivity with component sizes and counts | Rebuild components after every insertion including parallel edges and loops | — | [graph/incremental_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/incremental_components.hpp) |
| D30 | Offline connectivity across insertions and deletions using rollback and a time tree | Compare every query to BFS and verify duplicate edge lifetime accounting | D29 | [graph/connected_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp) |
| D31 | Condense strongly connected components to a deduplicated DAG in O(V+E) | Compare mutual reachability and topological order, retaining isolates | — | [graph/create_condensation_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/create_condensation_graph.hpp) |
| D32 | Build a block-cut forest and answer single-vertex separation queries | Remove vertices and recount reachability for every triple on small multigraphs | B21 | [graph/biconnected_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/biconnected_components.hpp) |

## Wave 9 · Graph decomposition

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D33 | Undirected core numbers with a linear bucket-peeling target | Compare repeated degree pruning for every k on all small simple graphs | — | [graph/core_numbers](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/core_numbers.hpp) |
| D34 | Smallest-last ordering with a degeneracy certificate | Replay each deletion and check the remaining degree against a full minimum scan | D33 | [graph/smallest_last_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/smallest_last_ordering.hpp) |
| D35 | Greedy vertex coloring for a supplied permutation with O(V+E) target | Check each color is the first legal one and bound colors for smallest-last order | D34 | [graph/sequential_vertex_coloring](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/sequential_vertex_coloring.hpp) |
| D36 | Enumerate maximal cliques with caller cancellation and explicit exponential limits | Exhaust vertex subsets and verify uniqueness, completeness and early exit | — | [graph/bron_kerbosch_all_cliques](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bron_kerbosch_all_cliques.hpp) |

## Wave 10 · Shortest paths and traffic

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D37 | Multi-source Dijkstra with source labels and reusable workspace | Compare a zero-cost super-source and reconstruct paths through equal-cost ties | — | [graph/dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |
| D38 | Resource-constrained paths with one bounded integer budget and dominance pruning | Compare an expanded vertex-budget graph and check budget and cost witnesses | D37 | [graph/r_c_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/r_c_shortest_paths.hpp) |
| D39 | Edge betweenness for unweighted graphs with original parallel edge identities | Enumerate all shortest edge sequences on diamonds and small multigraphs | B31 | [graph/betweenness_centrality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/betweenness_centrality.hpp) |
| D40 | Closeness centrality with explicit unreachable and scaling conventions | Compare all-pairs distance tables and check stars, cliques and disconnected cases | — | [graph/closeness_centrality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/closeness_centrality.hpp) |

## Wave 11 · Network optimization

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D41 | Push–relabel maximum flow with original edge flows and a minimum cut certificate | Compare existing flow values, conservation and every small cut with parallel arcs | — | [graph/push_relabel_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/push_relabel_max_flow.hpp) |
| D42 | Feasible circulation with lower bounds and vertex demands | Enumerate tiny integral flows and verify infeasibility on inconsistent balances | D41 | [graph/edmonds_karp_max_flow](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edmonds_karp_max_flow.hpp) |
| D43 | Undirected edge connectivity with a minimum disconnecting edge set | Exhaust edge deletions, including bridges, cycles and parallel edges | D41 | [graph/edge_connectivity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edge_connectivity.hpp) |
| D44 | Minimum-cost circulation by improving negative residual cycles with checked totals | Enumerate bounded integral circulations and verify residual optimality | D42 | [graph/cycle_canceling](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cycle_canceling.hpp) |

## Wave 12 · Structural graph algorithms

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D45 | Immediate dominators from a chosen entry with unreachable markers | Compare vertex deletion reachability and slow dominator-set intersections | — | [graph/dominator_tree](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dominator_tree.hpp) |
| D46 | Graph isomorphism with a bijection witness and explicit search limits | Compare exhaustive permutations and distinguish budget exhaustion from failure | — | [graph/isomorphism](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/isomorphism.hpp) |
| D47 | Planarity decision with a rotation system or obstruction witness | Validate face counts and obstruction subdivisions on generated planar and forbidden families | — | [graph/boyer_myrvold_planar_test](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/boyer_myrvold_planar_test.hpp) |
| D48 | Enumerate faces from a validated connected planar embedding in O(V+E) | Check every directed incidence occurs once, including bridges, and verify Euler’s identity | D47 | [graph/planar_face_traversal](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/planar_face_traversal.hpp) |

## Wave 13 · Planar measurements

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D49 | Exact doubled signed area for bounded integer rings with checked accumulation | Compare triangulations and translated, reversed and explicitly closed rings | B25 | [geometry/algorithms/area](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/area.hpp) |
| D50 | Centroid of bounded simple integer polygons as exact rational coordinates | Compare weighted triangle centroids and specify zero-area failure | D49 | [geometry/algorithms/centroid](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/centroid.hpp) |
| D51 | Point-to-segment squared distance with clamped projection and degenerate cases | Check endpoint minima, perpendicular interiors and exact tiny rational fixtures | — | [geometry/algorithms/distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/distance.hpp) |
| D52 | Polyline arc-length lookup after linear prefix preparation with O(log n) queries | Compare direct traversal at repeated points, exact vertices and out-of-range distances | D51 | [geometry/algorithms/line_interpolate](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/line_interpolate.hpp) |

## Wave 14 · Planar validation and clipping

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D53 | Check ring simplicity with an O(n²) segment baseline and witness indices | Compare all nonadjacent pairs including touching, backtracking and repeated closure | B27 | [geometry/algorithms/is_simple](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_simple.hpp) |
| D54 | Classify convex rings with explicit collinear and winding conventions in O(n) for simple input | Compare supporting half-planes and normalized hulls with redundant vertices | D53 | [geometry/algorithms/is_convex](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/is_convex.hpp) |
| D55 | Clip a closed segment to a closed axis-aligned box with exact endpoints | Check all box-side hits on a small grid including tangencies and zero-width boxes | B27 | [geometry/algorithms/intersection](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersection.hpp) |
| D56 | Intersect two convex polygons with a checked arithmetic policy and normalized output | Compare retained vertices plus pairwise intersections and area symmetry | D54, D55 | [geometry/algorithms/intersection](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersection.hpp) |

## Wave 15 · Spatial workloads

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D57 | Dual-tree intersection join with stable ID pairs and explicit self-join semantics | Compare sorted nested-loop pairs on duplicates, touching and all-overlap boxes | B32 | [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D58 | Nearest queries constrained by a box predicate with deterministic tie handling | Compare exhaustive filtered distance ranks and count visited nodes | original 14 | [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D59 | Batch box relocation preserving IDs with validation before mutation | Compare fresh incremental rebuilds, failed updates and arena reuse after deletions | B32 | [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D60 | Two-axis tiled bulk packing with the current first-axis packer as baseline | Audit occupancy and query hits and measure candidates on stripes, clusters and identical boxes | B32 | [geometry/index/detail/rtree/pack_create](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/detail/rtree/pack_create.hpp) |

## Wave 16 · Advanced graph workloads

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D61 | Weighted matching with optional exposed vertices and a bounded exact subset baseline | Enumerate pairings and validate matching weight, negative edges and ties | B30 | [graph/maximum_weighted_matching](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/maximum_weighted_matching.hpp) |
| D62 | Enumerate simple directed cycles once per rotation with a cancellation budget | Compare normalized vertex permutations including loops on tiny graphs | — | [graph/tiernan_all_cycles](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/tiernan_all_cycles.hpp) |
| D63 | Cuthill–McKee ordering with explicit component starts and a bandwidth report | Verify permutation inversion and recompute bandwidth on paths, grids and stars | — | [graph/cuthill_mckee_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cuthill_mckee_ordering.hpp) |
| D64 | Fixed-iteration PageRank with explicit dangling mass and convergence criteria | Compare dense matrix iterations, total mass, isolates and iteration-limit status | — | [graph/page_rank](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/page_rank.hpp) |

## Wave 17 · Range search

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D65 | Find the largest right endpoint satisfying a monotone aggregate predicate on a segment tree in O(log n) | Compare linear folds from every start and reject a predicate false on the identity | — | Deferred |
| D66 | Fenwick inverse prefix lookup over nonnegative frequencies in O(log n) | Compare cumulative Lists across zero runs, missing ranks and updates that would go negative | — | Deferred |
| D67 | Two-Fenwick range additions and range sums in O(log n) with checked coefficient arithmetic | Replay flat range edits, singleton and empty intervals and rollback after overflow | — | Deferred |
| D68 | Disjoint sparse table for static associative noncommutative folds in O(1) per query | Compare every interval of tagged concatenations with left-to-right folds | — | Deferred |

## Wave 18 · Range indexes

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D69 | Merge-sort tree for counting elements in a value interval inside a position window in O(log² n) | Exhaust both dimensions against filtered slices with duplicates and empty ranges | — | Partial · [range/algorithm/equal_range](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/equal_range.hpp) |
| D70 | Static wavelet matrix with range frequency and kth-order queries over bounded integers | Compare sorted windows, extreme ranks and missing values across bit widths | D13 | Deferred |
| D71 | Persistent segment tree with branching point updates and O(log n) new nodes per version | Keep flat snapshots for every branch and measure shared and reclaimed nodes | — | Deferred |
| D72 | Offline range queries for distinct counts with endpoint reordering and restored request order | Compare Set counts for every window and count inserted and removed positions | — | Deferred |

## Wave 19 · Two-dimensional queries

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D73 | Dense two-dimensional Fenwick point updates and rectangle sums in O(log(rows+1) × log(columns+1)) | Compare full-grid updates and every half-open rectangle on tiny grids | — | Deferred |
| D74 | Offline weighted point counting in rectangles by event sweep and compressed coordinates | Compare all point-query pairs, duplicated boundaries and negative weights | — | Partial · [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D75 | Sparse two-dimensional Fenwick structure for a declared update universe | Check undeclared updates leave state unchanged and compare dense queries after compression | D73 | Deferred |
| D76 | Dynamic union length of intervals over declared endpoints with multiplicity-aware removal | Compare unit cells and rebuilt interval unions after every edit | — | Partial · [icl/interval_set](https://github.com/boostorg/icl/blob/7de3f55655984e22f843238f7bd795fea3a5e08d/include/boost/icl/interval_set.hpp) |

## Wave 20 · Editable sequences

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D77 | Gap buffer with checked cursor moves, inserts and deletes and amortized local edits | Compare flat splice traces and count bytes moved on local and distant edits | — | Partial · [container/vector](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/vector.hpp) |
| D78 | Chunked rope with split, concatenate and indexed byte lookup using subtree lengths | Compare flattened bytes and audit height and length after adversarial splits | — | Deferred |
| D79 | Piece table with immutable original bytes and append-only additions | Replay overlapping edit histories against a flat List and audit all piece bounds | — | Deferred |
| D80 | Persistent undo and redo for byte sequences via shared snapshots with explicit retention limits | Verify branched histories and check reclaimed storage after pruning old versions | D78 | Deferred |

## Wave 21 · Dictionary search

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D81 | Compressed radix map with split and collapse of byte-labeled edges | Compare ByteTrie lookups, prefixes and deletes and inspect unary chains after mutation | — | Deferred |
| D82 | Aho–Corasick automaton with pattern IDs and overlapping chunk-spanning matches | Compare each pattern with independent KMP scans including duplicates and suffix matches | — | Deferred |
| D83 | Approximate trie lookup using native edit-distance rows with bounded pruning | Compare every stored key against an independent full edit table, including empty keys | — | Deferred |
| D84 | Lexicographic prefix pagination from an exclusive key cursor with a stated mutation policy | Compare sorted Dict slices and page boundaries for long shared prefixes | D81 | Deferred |

## Wave 22 · Static text indexes

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D85 | Suffix array over arbitrary bytes using prefix doubling and stable integer rank passes | Compare sorted suffix positions and verify inverse ranks for periodic and zero bytes | — | Partial · [range/algorithm/lexicographical_compare](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/lexicographical_compare.hpp) |
| D86 | Linear adjacent longest-common-prefix construction from a checked suffix array | Compare direct symbol walks and reject invalid permutations and inconsistent order | D85 | Deferred |
| D87 | Suffix-array occurrence ranges with explicit empty-pattern semantics | Compare sorted offsets against native KMP and check insertion positions for misses | D85 | Partial · [range/algorithm/equal_range](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/equal_range.hpp) |
| D88 | Longest repeated substring with deterministic witness positions and overlap policy | Exhaust pairs of suffixes and validate both returned spans on periodic text | D86 | Deferred |

## Wave 23 · Storage and identity

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D89 | Generational slot arena with stale and foreign key rejection and O(1) free-list reuse | Compare a live-ID Dict, force generation exhaustion and count destructor calls | — | Partial · [pool/object_pool](https://github.com/boostorg/pool/blob/740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4/include/boost/pool/object_pool.hpp) |
| D90 | Dense slot map with stable handles and swap removal repairing reverse locations | Compare every surviving handle after arbitrary removals and verify packed density | D89 | Deferred |
| D91 | Index-linked deque supporting O(1) unlink and relocation by validated handle | Replay both directions against a List, including self moves and stale handles | D89 | Partial · [container/list](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/list.hpp) |
| D92 | Sparse set over a bounded integer universe with constant-time membership and logical clear | Compare stdlib Set traces and verify inverse positions through clear and reuse | — | Deferred |

## Wave 24 · Priority structures

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D93 | Min–max heap with O(1) extrema and O(log n) deletion at either end | Alternate end deletions against a sorted multiset and audit level invariants | — | Partial · [container/set](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/set.hpp) |
| D94 | Monotone radix heap for unsigned priorities with explicit rejected insertions below the last pop | Compare BinaryHeap and count redistributions at bit boundaries | — | Partial · [heap/d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp) |
| D95 | Stable meldable heap with defined tie order across sources and ownership transfer | Compare sorted tagged drains, empty merges and moved payload destruction | — | [heap/pairing_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/pairing_heap.hpp) |
| D96 | Bucket queue for bounded nonnegative integer priorities with an occupancy bit index | Compare each minimum to a Dict scan and test empty buckets spanning multiple words | B01 | Partial · [heap/d_ary_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/d_ary_heap.hpp) |

## Wave 25 · Tree queries

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D97 | Euler-tour range-minimum LCA with O(1) queries after static preprocessing | Compare parent walks and existing binary lifting across disconnected forests | — | Deferred |
| D98 | Rerooted subtree sums using at most two ranges under a fixed traversal | Explicitly reroot at each vertex on small trees and compare descendant sets | — | Deferred |
| D99 | Lazy path additions and sums on heavy-light chains with O(log² n) operations | Replay explicit path walks and check cross-component rejection before updates | — | Deferred |
| D100 | Virtual tree construction over marked nodes and necessary LCAs in O(k log(k+1)) | Compare compressed root paths and pairwise distances with the original tree | D97 | Deferred |

## Wave 26 · Tree optimization

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D101 | Weighted tree diameter with a documented single-vertex and negative edge policy | Compare all simple paths and verify the returned endpoints and sum | — | Partial · [graph/eccentricity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/eccentricity.hpp) |
| D102 | Find all centroids of each forest component using subtree sizes in linear work | Remove each vertex and recount the largest remaining piece | — | Partial · [graph/connected_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/connected_components.hpp) |
| D103 | Centroid decomposition supporting nearest marked vertex queries and toggles | Compare multi-source BFS after each toggle and verify logarithmic decomposition depth | D102 | Partial · [graph/breadth_first_search](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/breadth_first_search.hpp) |
| D104 | Maximum-weight independent vertex set of a forest with an explicit chosen set | Exhaust vertex subsets and verify adjacency exclusion and objective for signed weights | — | Deferred |

## Wave 27 · Graph views and files

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D105 | Lazy edge-filtered graph view with fixed IDs and stated traversal cost | Compare materialized filtered graphs for every predicate mask on small inputs | — | [graph/filtered_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/filtered_graph.hpp) |
| D106 | Implicit rectangular grid graph with per-axis wrapping and deduplicated neighbors | Build explicit adjacency for dimensions zero through four and compare BFS layers | — | [graph/grid_graph](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/grid_graph.hpp) |
| D107 | Parse bounded DIMACS maximum-flow instances with checked one-based IDs and line errors | Check literal fixtures, missing terminals, incorrect edge counts and solution values | — | [graph/read_dimacs](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/read_dimacs.hpp) |
| D108 | Write deterministic DIMACS flow instances preserving capacities and parallel edges | Compare canonical record lists and parse with D107 including empty arc sets | D107 | [graph/write_dimacs](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/write_dimacs.hpp) |

## Wave 28 · Graph distances

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D109 | Zero-one BFS with a deque and O(V+E) target plus original edge witnesses | Compare Dijkstra distances and follow every returned path through zero-cost cycles | — | Partial · [graph/dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |
| D110 | Dial shortest paths for integer weights in [0, W] with circular buckets | Compare heap distances and force repeated bucket wrap, W=0 and disconnected rows | D96 | Partial · [graph/dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |
| D111 | Bidirectional Dijkstra for a single source-target query with a proven stop rule | Compare all pairs against forward searches on asymmetric graphs and validate stitched paths | D26 | Partial · [graph/dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |
| D112 | Enumerate up to k shortest loopless paths with deterministic handling of equal costs | Enumerate all simple paths on tiny graphs and compare cost groups, edge identity and exhaustion | — | Partial · [graph/dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |

## Wave 29 · Graph statistics

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D113 | Undirected triangle counts per vertex using degree-oriented intersections | Compare every triple and verify the sum equals three times the global count | — | Partial · [graph/clustering_coefficient](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/clustering_coefficient.hpp) |
| D114 | Local and global clustering coefficients with an explicit low-degree policy | Count neighbor pairs directly on cliques, stars, cycles and isolates | D113 | [graph/clustering_coefficient](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/clustering_coefficient.hpp) |
| D115 | Unweighted eccentricities, radius, diameter and center sets per component | Compare all-pairs distances and verify farthest-vertex witnesses for singleton components | — | [graph/eccentricity](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/eccentricity.hpp) |
| D116 | Mean geodesic distance with reachable-pair counts and disconnected policies | Compare full distance matrices under directed and undirected conventions | — | [graph/geodesic_distance](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/geodesic_distance.hpp) |

## Wave 30 · Graph witnesses

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D117 | Maximum bipartite matching to minimum vertex cover via alternating reachability | Exhaust vertex subsets and verify every edge is covered and cover size equals matching size | — | Partial · [graph/max_cardinality_matching](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/max_cardinality_matching.hpp) |
| D118 | Directed Euler trail with input edge IDs and endpoint feasibility checks in O(V+E) | Enumerate short edge permutations and verify continuity, loop use and total coverage | — | Deferred |
| D119 | Strong orientation of a connected bridgeless graph or a bridge witness | Check both traversal directions and compare bridge rejection by individual edge deletion | B21 | Partial · [graph/strong_components](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/strong_components.hpp) |
| D120 | Construct a second distinct spanning tree of minimum possible weight using path maxima | Enumerate small spanning trees, compare equal-cost alternatives and validate edge exchanges | — | Partial · [graph/kruskal_min_spanning_tree](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/kruskal_min_spanning_tree.hpp) |

## Wave 31 · Computational geometry

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D121 | Closest pair of bounded integer points with original IDs in O(n log n) | Compare all squared distances, duplicate positions and sorted collinear inputs | — | Partial · [geometry/algorithms/distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/distance.hpp) |
| D122 | Farthest pair via rotating calipers on a convex hull with parallel-edge tie handling | Compare exhaustive distances and verify empty, singleton and collinear policies | B25 | Partial · [geometry/algorithms/convex_hull](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/convex_hull.hpp) |
| D123 | Union perimeter for bounded axis-aligned rectangles with grouped coincident events | Compare exposed unit edges on nested, overlapping and touching rectangles | D76 | Partial · [polygon/polygon_90_set_data](https://github.com/boostorg/polygon/blob/ddb9c8adadbbb539fe52cb7f8ee0a446ba5ead04/include/boost/polygon/polygon_90_set_data.hpp) |
| D124 | Smallest enclosing disk in 2D with a bounded-support witness and explicit tolerance | Enumerate disks defined by one, two or three points and check all points are contained | — | Deferred |

## Wave 32 · Spatial search

| ID | Deliverable | Independent check | Reuse | Boost candidate |
|---|---|---|---|---|
| D125 | Static two-dimensional kd-tree with median splits and subtree boxes | Compare closed range queries to scans and verify balanced depth on repeated coordinates | — | Partial · [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D126 | Best-first kd-tree k-nearest search with distance and input-ID ties | Compare exhaustive sorted distances, empty sets and k beyond cardinality | D125 | Partial · [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D127 | Uniform spatial hash for moving points with exact radius filtering and cell-boundary checks | Replay moves against a linear scan including negative coordinates and coincident points | — | Partial · [geometry/index/rtree](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/index/rtree.hpp) |
| D128 | Offline rectangle intersection reporting with closed boundary semantics and unique ordered ID pairs | Compare every pair against direct inequalities and measure peak active entries and emitted pairs | — | Partial · [geometry/algorithms/intersects](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/intersects.hpp) |
