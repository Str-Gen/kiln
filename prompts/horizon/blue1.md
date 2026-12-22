# blue1 · D01–D64

Draft only. Read the [scope, review rules and comparison limits](README.md) first.
The reuse column names starting points. A dash means no special dependency.
Each header is an inspection candidate at the planning revision.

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
