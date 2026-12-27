# Kiln project map

**Kiln** is the proposed umbrella name. It is short in imports such as
`kiln.graph`, fits Pyre and Balsa, and can cover both low-level containers
and numerical solvers. The project still builds `datastructures.mojoc` and
consumers still import `datastructures`. Check registry availability before
publishing. No registry name has been reserved.

## Source inventory on Mojo 1.3.0

For the current package, see the [Boost comparison](../README.md#boost-and-kiln-at-a-glance),
[remaining work](roadmap.md#remaining-work) and [public exports](../src/datastructures/__init__.mojo).
The table groups selected [source files](../src/datastructures) by proposed
home. See the [C-series](horizon.md#components), [B-series](blue1/audit.md),
[D-series](blue1/horizon.md) and [E-series](../prompts/e-series.md) for
the wider scope. Names are file stems. The initializer remains the
compatibility layer.

| Proposed module | Existing files | Reason to group them |
|---|---|---|
| core | monoid | Shared laws, identities and associated types |
| integer | integer_factors, integer_bounds, integer_128 | Checked magnitude arithmetic, bounds, masks and [128-bit operations](integer-128.md) |
| ratios | static_ratio | [Compile-time fractions and common periods](static-ratio.md) |
| decimal arithmetic | decimal64 | [Finite decimal64 arithmetic, text, rounding and adjacency](decimal64.md) |
| packed matrices | packed_matrix | [Symmetric and Hermitian storage, products and updates](packed-matrix.md) |
| tensor products | tensor_product | [Outer products, axis transforms and contractions](tensor-products.md) |
| time integration | explicit_stepper | [Fixed-step RK4, midpoint, Cash–Karp and observation grids](explicit-steps.md) |
| adaptive drivers | adaptive_integration | [Controlled endpoints, dense grids, budgets and observers](adaptive-integration.md) |
| separable and stiff systems | stiff_stepper | [Symplectic Euler, McLachlan, implicit Euler and Rosenbrock](stiff-steps.md) |
| streaming quantiles | quantile_markers | [Joint and weighted P² estimates and CDFs](quantile-markers.md) |
| streaming density and tails | streaming_tails | [Calibrated probability histograms and exact tails](streaming-tails.md) |
| weighted statistics | weighted_moments | [Covariance, raw moments, skewness and excess](weighted-moments.md) |
| signal measurements | signal_metrics | [Gini, Hoyer and signal-to-noise estimates](signal-metrics.md) |
| log transforms | log_transforms | [Logistic functions and addition in log space](log-transforms.md) |
| elementary differences | elementary_differences | [Perturbed powers, roots and cardinal hyperbolic sine](elementary-differences.md) |
| simulation streams | random_words | [Counter words and parallel xoshiro256 streams](random-words.md) |
| objective minimization | objective_minimization | [Bounded search and gradient steps](objective-minimization.md) |
| structured systems | sparse_matrix, triangular_matrix | [Banded rows, transposed products and triangular solves](banded-triangular.md) |
| complex sparse matrices | complex_sparse | [Compressed rows, adjoints and sparse products](complex-sparse.md) |
| exact fractions | big_rational, _big_gcd | [Arbitrary precision ratios, arithmetic and binary64 conversion](big-rational.md) |
| arbitrary precision | big_integer, _big_words, _big_division | [Signed integer arithmetic, bit operations, roots and interchange](big-integer.md) |
| geometry | fixed_vector, cross_product, vector_matrix, static_matrix, minor_matrix, small_determinant, small_inverse, quaternion | Fixed shapes, coordinate policies and rotations |
| random | random_engines, seed_sequence, digital_net, faure, continuous_sampling | Engine state, quasi-random points and sampling |
| algorithm | scan, histogram, integer_sort, bounds, selection, _integer_partition, sorted_sets, kmp, horspool, range_operations, sorted_operations, ordering, sequences, planning, partitions, streaming, batch_processing | Prefix operations, sorting, selection, ordered ranges and sequence search |
| statistics | statistics, sample_statistics, distributions, rolling, resampling | Streaming summaries, probability and resampling |
| model checks | _binary_scale, linear_regression, chatterjee, anderson_darling, signal_statistics | [Least squares, rank dependence, normality and signal power](model-checks.md) |
| inference | _inference, _test_tails, student_test, mean_z_test, runs_test, ljung_box | [Mean comparisons and tests of serial structure](inference.md) |
| special functions | _special, _float_pair, gamma_functions, _psi, digamma, trigamma, polygamma | [Signed log gamma, ratios and derivatives](gamma-functions.md) |
| probability kernels | _gamma_density, _gaussian_coordinates, _probability, incomplete_gamma, incomplete_beta, inverse_error, owens_t | [Incomplete integrals, quantiles and normal tails](probability-kernels.md) |
| count distributions | count_distribution, count_laws | [Mass, direct tails and integer inverses](count-distributions.md) |
| specialized laws | inference_distributions, specialized_distributions, von_mises | [Inverse gamma, inverse Gaussian, hyperexponential and circular laws](specialized-distributions.md) |
| count sampling | random_sampler, count_sampling, _gamma_sample | [Generate binomial counts, waiting counts and event counts](count-sampling.md) |
| gamma sampling | gamma_sampling, _gamma_sample | [Draw times, proportions and variance ratios](gamma-sampling.md) |
| tail sampling | tail_sampling | [Student, Weibull, inverse Gaussian and maximum draws](tail-sampling.md) |
| noncentral laws | noncentral_distributions, _poisson_mixture, noncentral_t | [Poisson mixtures and signed normal shifts](noncentral-distributions.md) |
| continuous distributions | continuous_distribution, positive_distributions, bounded_distributions, location_distributions, skew_normal, inference_distributions, extreme_distributions, distributions | [Densities, tails and inverses](positive-distributions.md), [bounded laws](bounded-distributions.md), [location and scale](location-distributions.md), [classical inference](inference-distributions.md) and [radii and maxima](extreme-distributions.md) |
| real functions | _pi_reduce, lambert_w, exponential_integral, riemann_zeta, cardinal_sine | [Lambert W, exponential integrals, zeta and sinc](transcendentals.md) |
| wave functions | cyl_bessel, modified_bessel, bessel_prime, airy | [Real cylinder functions and Airy solutions](wave-functions.md) |
| elliptic integrals | carlson | [Real symmetric forms, pole handling and scaling](carlson.md) |
| Legendre integrals and Jacobi functions | elliptic_integrals, jacobi_elliptic | [Modulus, real arcs and large phases](elliptic-integrals.md) |
| spectral tools | chebyshev, chebyshev_transform, jacobi, spherical_harmonic | [Series, approximation and real or complex bases](spectral-tools.md) |
| orthogonal bases | three_term, associated_legendre, laguerre, hermite, gegenbauer | [Orthogonal polynomials and user-defined recurrences](orthogonal-bases.md) |
| numerics | _compensated, _exact_products, numerical_stability, polynomial, estrin, root_finding, _root_dyadic, real_roots, series, convergents, series_sum, cohen_acceleration, _differentiation, taylor_jet, gradient_tape, _real_samples, adaptive_difference, lanczos_derivative, interpolation, shape_cubic, _knot_lookup, higher_hermite, parametric, _real_fft, cardinal, quadrature, _quadrature_samples, gauss_kronrod, gauss_hermite, sinh_sinh, ooura_fourier, dense_matrix, sparse_matrix, linear_systems, iterative_solvers, time_stepping, signals, raster, image_analysis | Numerical kernels, solvers, signal and image processing |
| text | text_operations, stream_text, search_replace, decimal, records, record_formats, uuid, calendar, url, uri, json, json_fields, json_pointer, json_serializer, json_tree, telemetry | Text, record formats and incremental parsing |
| containers | bounded_queue, circular_buffer, static_vector, small_vector, multi_index, bimap, flat_map, flat_set, hash_map, hash_set, ordered_map, ordered_multiset, byte_trie | Sequence, key and prefix access |
| trees | binary_search_tree, red_black_tree, avl_tree, b_tree, splay_tree, scapegoat_tree, treap, order_statistic_tree | Tree balancing, rank and selection |
| heap | heaps, priority_queue, indexed_priority_queue | Value queues and indexed updates |
| bits | dynamic_bitset, roaring_bitmap, endian | Dense and compressed membership and binary fields |
| ranges | fenwick_tree, segment_tree, lazy_segment_tree, sparse_table, interval_map, interval_set, interval_overlap_tree | Aggregate queries, updates and interval algebra |
| spatial | ball_tree, r_tree, _box_distance | Point distances and bounding boxes |
| graph | graph, graph_algorithms, disjoint_set, rollback_disjoint_set, strongly_connected_components, two_sat, weighted_graph_algorithms, astar, floyd_warshall, maximum_flow, minimum_cost_flow, bipartite_matching, tree_queries | Traversal, connectivity, paths, flows, matching and rooted forests |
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
3. Move graph after heap and ranges. Dijkstra and A* use the indexed queue and heavy-light
   decomposition uses the segment tree. Keep SCC and 2-SAT beside the graph
   representation while they share private limits.
4. Isolate objective and random policies before moving optimization. Several
   solvers import `_DERandom` through differential evolution. Binary optimizers
   also need bits. Split distributions only when independent release cycles
   justify separate version pins.

## Original priorities

The [15 original assignments](../prompts/README.md) are implemented.
After the six priorities below came ordered search, bounded history,
selection, bidirectional indexing, sorted set operations, A*, byte search,
nearest-box queries and binary interchange. The [roadmap](roadmap.md#remaining-work)
tracks subsequent work.

Ranked by reuse across current modules, gaps in the pinned standard library
and the cost of testing a precise contract. The first three form a path from
counts to offsets to grouped records. These are engineering priorities,
without throughput claims.

| Priority | Boost target and first deliverable | Acceptance check |
|---|---|---|
| 1 · delivered | [Algorithm](references.md#boostalgorithm-prefix-scans) inclusive and exclusive scans for offsets, batch boundaries and prefix aggregates | Every ternary input through length seven against two Boost revisions, plus native noncommutative tests |
| 2 · delivered | [Regular histogram](histogram.md) with checked UInt64 counts and explicit underflow and overflow bins. Feed counts into exclusive scan for bucket offsets. | [Boost.Histogram](references.md#boosthistogram-regular-axis) edge and storage comparisons, independent counts and merge equivalence |
| 3 · delivered | [Stable integer sort](integer-sort.md) by projected UInt32 and Int32 keys | Compare sorted keys and payload permutation on duplicates, sorted, reverse and skewed inputs. Check stability separately. |
| 4 · delivered | [StaticVector](static-vector.md) with compile-time capacity and checked insertion. SmallVector reuses it before spilling to the heap. | [Boost.Container comparison](references.md#boostcontainer-static-vector), move-only values, borrow invalidation and exactly-once destruction |
| 5 · delivered | [RunningStats](statistics.md) for streaming count, mean and variance | Specify population versus sample, empty and singleton behavior. Compare split and merged streams within explicit error bounds. |
| 6 · delivered | [MultiIndex](multi-index.md) with a unique hash index and an ordered nonunique index | [Boost.MultiIndex traces](references.md#boostmultiindex-two-views) and independent native models after every update, including collision rollback |

Mojo 1.3 already provides [stable and unstable comparison sorting](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/builtin/sort.mojo),
[collections](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/collections/__init__.mojo)
including Counter, Dict, Set, Deque and BinaryHeap, and
[functional algorithms](https://github.com/modular/modular/blob/10bc34d0f7556a865a901890a862fc7d1e4fe06b/Mojo/stdlib/std/algorithm/__init__.mojo).
A regular histogram adds interval semantics to counting. Projected integer
sorting offers a concrete experiment against the existing comparator path.
MultiIndex combines both views with checked replacement of owned records.

New comparisons use [Boost HEAD as inspected on 2026-12-21](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c)
and the linked module revisions under the Boost Software License 1.0.
Use Boost 1.93.0 as a release fallback. Older evidence in
[references](references.md) applies only to its recorded revisions.
