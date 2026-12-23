# Kiln project map

**Kiln** is the proposed umbrella name. It is short in imports such as
`kiln.graph`, fits Pyre and Balsa, and can cover both low-level containers
and numerical solvers. The project still builds `datastructures.mojoc` and
consumers still import `datastructures`. Check registry availability before
publishing. No registry name has been reserved.

## Source inventory on Mojo 1.3.0

The table assigns each implementation file in [src/datastructures](../src/datastructures)
to one proposed home. Names are file stems. The initializer remains the
compatibility layer. The groups describe existing code, including features
with no direct Boost equivalent.

| Proposed module | Existing files | Reason to group them |
|---|---|---|
| core | monoid | Shared laws, identities and associated types |
| algorithm | scan, integer_sort, bounds, selection, _integer_partition, sorted_sets, kmp, horspool, range_operations, sorted_operations, ordering, sequences, planning, partitions, streaming, batch_processing | Prefix operations, sorting, selection, ordered ranges and sequence search |
| statistics | statistics, sample_statistics, distributions, rolling, resampling | Streaming summaries, probability and resampling |
| numerics | _compensated, _exact_products, numerical_stability, interpolation, quadrature, dense_matrix, sparse_matrix, linear_systems, iterative_solvers, time_stepping, signals, raster, image_analysis | Numerical kernels, solvers, signal and image processing |
| text | text_operations, stream_text, search_replace, decimal, records, record_formats, uuid, calendar, url, uri, json, json_fields, json_pointer, json_serializer, json_tree, telemetry | Text, record formats and incremental parsing |
| containers | bounded_queue, small_vector, flat_map, flat_set, hash_map, hash_set, ordered_map, ordered_multiset, byte_trie | Sequence, key and prefix access |
| trees | binary_search_tree, red_black_tree, avl_tree, b_tree, splay_tree, scapegoat_tree, treap, order_statistic_tree | Tree balancing, rank and selection |
| heap | heaps, priority_queue, indexed_priority_queue | Value queues and indexed updates |
| bits | dynamic_bitset, roaring_bitmap, endian | Dense and compressed membership and binary fields |
| ranges | fenwick_tree, segment_tree, lazy_segment_tree, sparse_table, interval_map, interval_set, interval_overlap_tree | Aggregate queries, updates and interval algebra |
| spatial | ball_tree, r_tree | Point distances and bounding boxes |
| graph | graph, graph_algorithms, disjoint_set, rollback_disjoint_set, strongly_connected_components, two_sat, weighted_graph_algorithms, floyd_warshall, maximum_flow, minimum_cost_flow, bipartite_matching, tree_queries | Traversal, connectivity, paths, flows, matching and rooted forests |
| optimize | _optimization_random, differential_evolution, binary_genetic_algorithm, compact_genetic_algorithm, simulated_annealing, cma_es, lbfgs, bayesian_optimization, genetic_programming, map_elites, moea_d, monte_carlo_tree_search, neat, nsga_ii, nsga_iii | Objective protocols, seeded search, ranking and solver results |

The last five [Horizon waves](horizon.md#components) reuse
the existing package. Iterative solvers use CSR storage and
scaled norms. Signal processing shares compensated sums and
exact product accumulation. Image analysis uses the raster
view, whose bounds check shares the dense matrix stride helper.
Batch processing uses the heap sift from ordering, map entries
from the ordered map and the existing monoid trait. Keep those
dependencies together when integrating the modules.

### Split order

1. **Done** — extract `Monoid` and `IdempotentMonoid` from the segment tree.
   The same policies now drive scans and range queries. The old segment-tree
   imports remain available. See [prefix scans](scan.md).
2. Move leaf modules into the new namespace together with a compatibility
   package. Test old and new consumers from both sources and compiled packages.
   Keep the red-black tree and its ordered wrappers together until the wrappers
   no longer import private `_Link`. Keep flat map with flat set and `MapEntry`.
3. Move graph after heap and ranges. Dijkstra uses the indexed queue and heavy-light
   decomposition uses the segment tree. Keep SCC and 2-SAT beside the graph
   representation while they share private limits.
4. Isolate objective and random policies before moving optimization. Several
   solvers import `_DERandom` through differential evolution. Binary optimizers
   also need bits. Split distributions only when independent release cycles
   justify separate version pins.

## What to build next

The [15 Astra assignments](../prompts/README.md) expand the first six
priorities below. The next nine cover ordered search, bounded history,
selection, bidirectional indexing, sorted set operations, A*, byte search,
nearest-box queries and binary interchange. The schedule pairs independent
work on the two hosts. It does not imply implementation status.

Ranked by reuse across current modules, gaps in the pinned standard library
and the cost of testing a precise contract. The first three form a path from
counts to offsets to grouped records. These are engineering priorities,
without throughput claims.

| Priority | Boost target and first deliverable | Acceptance check |
|---|---|---|
| 1 · delivered | [Algorithm](references.md#boostalgorithm-prefix-scans) inclusive and exclusive scans for offsets, batch boundaries and prefix aggregates | Every ternary input through length seven against two Boost revisions, plus native noncommutative tests |
| 2 | [Histogram](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/axis/regular.hpp) with one regular axis, integer counts and explicit underflow and overflow bins. Feed counts into exclusive scan for bucket offsets. | Compare every bin at exact edges, adjacent representable values and outliers. Check count conservation and merge equivalence. |
| 3 | [Sort](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/integer_sort.hpp) integer sorting by projected key. Start with UInt32 keys and payloads, then signed keys. | Compare sorted keys and payload permutation on duplicates, sorted, reverse and skewed inputs. Check stability separately if promised. |
| 4 | [Container](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/static_vector.hpp) fixed-capacity vector with compile-time capacity and checked insertion. Existing SmallVector spills to the heap. | Zero and full capacity, unchanged contents on rejection, owned strings and exactly-once destruction |
| 5 | [Accumulators](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/variance.hpp) streaming count, mean and variance for solver traces | Specify population versus sample, empty and singleton behavior. Compare split and merged streams within explicit error bounds. |
| 6 | [MultiIndex](https://github.com/boostorg/multi_index/blob/ba30d1e16e3623c4f17c6b4f089cadb68901fa35/include/boost/multi_index_container.hpp) one record store with a unique hash index and an ordered nonunique index | Differential traces for insert, replace, collision rollback and erase. Both indexes must agree after each step. |

Mojo 1.3 already provides [stable and unstable comparison sorting](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/builtin/sort.mojo),
[collections](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/collections/__init__.mojo)
including Counter, Dict, Set, Deque and BinaryHeap, and
[functional algorithms](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/algorithm/__init__.mojo).
A regular histogram adds interval semantics to counting. Projected integer
sorting offers a concrete experiment against the existing comparator path.
MultiIndex has the largest ownership and rollback burden, so it comes later.

New comparisons use [Boost HEAD as inspected on 2026-12-21](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
and the linked module revisions under the Boost Software License 1.0.
Use Boost 1.93.0 as a release fallback. Older evidence in
[references](references.md) applies only to its recorded revisions.
