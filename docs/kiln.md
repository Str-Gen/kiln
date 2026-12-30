# Kiln project map

**Kiln** is the proposed umbrella name. It is short in imports such as
`kiln.graph`, fits Pyre and Balsa, and can cover both low-level containers
and numerical solvers. The project still builds `datastructures.mojoc` and
consumers still import `datastructures`. Check registry availability before
publishing. No registry name has been reserved.

## Source inventory on Mojo 1.3.0

For the current package, see the [Boost comparison](../README.md#boost-and-kiln-at-a-glance),
[combined checks](combined-checks.md), [remaining work](roadmap.md#remaining-work)
and [public exports](../src/datastructures/__init__.mojo).
The table groups selected [source files](../src/datastructures) by proposed
home. See the [C-series](horizon.md#components), [B-series](blue1/audit.md),
[D-series](blue1/horizon.md), [E-series](../prompts/e-series.md) and
[F-series](../prompts/f-series.md) for the wider scope. Names are file
stems. The initializer remains the compatibility layer.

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
| weighted tails | weighted_tails | [Weighted tails](weighted-tails.md) |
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
| algorithm | scan, histogram, integer_sort, bounds, selection, _integer_partition, sorted_sets, kmp, horspool, range_operations, sorted_operations, permutation, stable_partition, merge_sorted, adjacent_runs, byte_string_order, _radix, float_sort, partial_sort_copy, ordering, sequences, planning, partitions, streaming, batch_processing | Prefix operations, sorting, selection, ordered ranges and sequence search |
| statistics | statistics, sample_statistics, distributions, rolling, resampling | Streaming summaries, probability and resampling |
| model checks | _binary_scale, linear_regression, chatterjee, anderson_darling, signal_statistics | [Least squares, rank dependence, normality and signal power](model-checks.md) |
| inference | _inference, _test_tails, student_test, mean_z_test, runs_test, ljung_box | [Mean comparisons and tests of serial structure](inference.md) |
| conditioning | summation_condition, evaluation_condition, arithmetic_geometric, centered_fraction | [Condition numbers, AGM and centered fractions](conditioning.md) |
| exact counting | exact_counting | [Exact counting](exact-counting.md) |
| interpolation | cardinal_b_spline, uniform_splines, vector_barycentric | [Uniform splines and vector curves](uniform-splines.md) |
| law sampling | law_sampling | [Sampling from existing laws](law-sampling.md) |
| alternative quadrature | series_expansion, unit_square, monte_carlo_box | [Alternative expansions and quadrature](alternative-quadrature.md) |
| binary64 diagnostics | float_steps | [Representable steps, spacing and comparisons](float-steps.md) |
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
| elliptic complements | elliptic_complements | [Elliptic complements](elliptic-complements.md) |
| spectral tools | chebyshev, chebyshev_transform, jacobi, spherical_harmonic | [Series, approximation and real or complex bases](spectral-tools.md) |
| orthogonal bases | three_term, associated_legendre, laguerre, hermite, gegenbauer | [Orthogonal polynomials and user-defined recurrences](orthogonal-bases.md) |
| numerics | _compensated, _exact_products, numerical_stability, polynomial, estrin, root_finding, _root_dyadic, real_roots, series, convergents, series_sum, cohen_acceleration, _differentiation, taylor_jet, gradient_tape, _real_samples, adaptive_difference, lanczos_derivative, interpolation, shape_cubic, _knot_lookup, higher_hermite, parametric, _real_fft, cardinal, quadrature, _quadrature_samples, gauss_kronrod, gauss_hermite, sinh_sinh, ooura_fourier, dense_matrix, strassen, sparse_matrix, linear_systems, iterative_solvers, time_stepping, signals, raster, image_analysis | Numerical kernels, solvers, signal and image processing |
| text | text_operations, stream_text, search_replace, decimal, records, record_formats, uuid, calendar, url, uri, json, json_fields, json_pointer, json_serializer, json_tree, telemetry | Text, record formats and incremental parsing |
| containers | bounded_queue, forward_list, circular_buffer, static_vector, small_vector, multi_index, bimap, flat_map, flat_set, hash_map, hash_set, hash_multimap, ordered_map, ordered_multiset, byte_trie | Sequence, key and prefix access |
| trees | binary_search_tree, red_black_tree, avl_tree, b_tree, splay_tree, scapegoat_tree, treap, order_statistic_tree | Tree balancing, rank and selection |
| heap | heaps, priority_queue, indexed_priority_queue, addressable_fibonacci_heap | Value queues and [addressable priorities](addressable-storage.md#addressable-priorities) |
| storage | slot_arena, linked_deque, space_optimized_buffer | [Range transfer and variable reservations](addressable-storage.md) |
| bits | dynamic_bitset, roaring_bitmap, endian, crc | Dense and compressed membership, binary fields and checksums |
| bytes | _ascii_digits, _lane_mask, hex_codec, integer_text, ascii_trim, byte_split, escaped_list, byte_replace, boyer_moore | ASCII conversion, splitting, decoding and byte search |
| checked arithmetic | _wide_integer, rational, checked_integer | [Canonical fractions, scalar and lane faults, first-error batches](checked-values.md) |
| packed masks | tribool, blocked_bloom, _fold_hash | [Nullable Boolean columns and word-local membership](packed-masks.md) |
| histograms | histogram_nd, histogram_batch, histogram_transform | [Flow bins, weighted columns and reductions](multidimensional-histograms.md) |
| arrays | _array_layout, multi_array, tensor_view | [Row-major ownership, borrowed transforms and packing](multi-array.md) |
| sparse products | sparse_vector, csr_matmul, csr_dense | [Compressed vectors](sparse-vector.md) and [compressed rows times sparse or dense matrices](sparse-products.md) |
| streaming statistics | paired_stats, weighted_stats, rolling_variance, p_square_quantile | [Centered moments, bounded windows and five-marker quantiles](streaming-summaries.md) |
| ranges | fenwick_tree, segment_tree, lazy_segment_tree, sparse_table, interval_map, interval_set, interval_overlap_tree | Aggregate queries, updates and interval algebra |
| spatial | ball_tree, r_tree, _box_distance | Point distances and bounding boxes |
| lazy ranges | strided_view, filtered, transformed, zip_view | [Borrowed positions, single-pass adapters and SIMD lanes](lazy-ranges.md) |
| range composition | transform_scan, indexed_view, adjacent_filtered, uniqued | [Fused prefixes, reversal, labels and neighbor tests](range-composition.md) |
| byte tokenization | literal_search, char_tokens, offset_tokens, trim_runs | [Lazy literal matches and gaps, separators, field schedules and run compression](tokenization.md) |
| sequence queries | quantifiers, reverse_search, partition_queries, sorted_until, _lane_search | [Quantifiers, backward matches, partition lookup and prefix checks](sequence-queries.md) |
| conversion | numeric_cast, integer_rounding, clamp_range, endian_batch, _wire_groups | [Checked conversion and clipping](numeric-conversion.md), [packed fields](endian.md) |
| floating conversions | float_conversion | [Checked numeric conversions](float-conversion.md) |
| indexed tensors | indexed_tensor | [Signed array views](indexed-tensor.md) |
| exact matrices | exact_matrix | [Exact fixed matrices](exact-matrix.md) |
| intensity maps | intensity, adaptive_equalization | [Histogram matching and adaptive equalization](intensity.md) |
| mixed derivatives | mixed_jet, jet_hessian | [Mixed partial derivatives](mixed-jet.md) |
| elementary intervals | interval_elementary | [Interval elementary functions](interval-elementary.md) |
| mixed histograms | binning_axis, mixed_axes, mixed_histogram | [Mixed histograms](mixed-histogram.md) |
| wide integer text | integer_text | [Integer text](integer-text.md) |
| extended decimal | decimal_special | [Decimal special values](decimal-special.md) |
| custom dimensions | dimension_system, exact_unit | [Custom dimensions](custom-dimensions.md) |
| sparse transforms | csr_transform, csr_transpose_product | [Sparse matrix transforms](sparse-transforms.md) |
| adaptive Rosenbrock | stiff_stepper, rosenbrock_dense | [Adaptive Rosenbrock integration](rosenbrock-control.md) |
| orthogonal overlays | orthogonal_overlay | [Orthogonal polygon overlays](orthogonal-overlay.md) |
| spherical paths | spherical_path | [Spherical paths](spherical-paths.md) |
| threshold tails | threshold_tail | [Threshold tails](threshold-tails.md) |
| Fourier transforms | fourier, _real_fft | [Fourier transforms](fourier-transforms.md) |
| growing histograms | growing_histogram | [Growing histograms](growing-histograms.md) |
| noncentral samplers | noncentral_sampling | [Noncentral samplers](noncentral-samplers.md) |
| hexadecimal floats | hex_float | [Hexadecimal floating point](hex-float.md) |
| image derivatives | image_derivatives | [Image derivatives](image-derivatives.md) |
| hyperbolic intervals | interval_elementary | [Hyperbolic intervals and arctangent](interval-hyperbolic.md) |
| affine image sampling | image_sampling | [Affine image sampling](image-sampling.md) |
| wide products | integer_128 | [Wide products](wide-products.md) |
| binomial inference | binomial_inference | [Exact binomial inference](binomial-inference.md) |
| sparse triangular solves | csr_solve | [Sparse triangular solves](csr-solve.md) |
| circular transforms | fourier | [Circular transforms](circular-transforms.md) |
| mixed transforms | mixed_histogram, mixed_axes | [Mixed histogram transforms](mixed-transforms.md) |
| affine units | affine_unit | [Exact affine units](affine-units.md) |
| spherical projections | spherical_projection, spherical_path | [Spherical projections](spherical-projections.md) |
| Haar transforms | haar | [Haar transforms](haar.md) |
| positive means | positive_mean | [Positive stream means](positive-means.md) |
| grayscale morphology | image_analysis | [Clipped rectangular opening](gray-morphology.md) |
| graph metrics | degree_centrality, sloan_ordering, edge_coloring, mean_cycle | [Counts, ordering, colors and exact cycle witnesses](graph-metrics.md) |
| polylines | polyline_transform, polyline_distance | [Vertex selection, subdivision and discrete distances](polyline-geometry.md) |
| byte expressions | byte_regex, _regex_compile | [Compile, match, locate and replace byte patterns](byte-regex.md) |
| durations and civil time | tick_duration, integer_rounding, civil_time | [Convert periods, shift and format timestamps](civil-time.md) |
| SI units | si_quantity, temperature | [Dimensioned arithmetic, scaled units and temperature](si-units.md) |
| pools and shared values | block_pool, flyweight | [Reusable blocks, live keys and immutable handles](block-pools.md) |
| event delivery | event_signal | [Ordered callbacks, scoped links, blocking and results](event-signal.md) |
| parsers | byte_parser, parse_search | [Byte recognition, composition, search and replacement](byte-parser.md) |
| formatting | positional_format | [Reusable patterns, integer and quoted fields, writer joins](positional-format.md) |
| intrusive records | intrusive | [Borrowed lists, independent hooks and queue](intrusive.md) |
| ownership | pointer_container | [Pointer vector, transfer, cloning and sorted map](pointer-container.md) |
| alignment | alignment | [Offsets, subspans, typed buffers and arenas](alignment.md) |
| lifetime | scope | [Scope actions and resource ownership](scope.md) |
| control flow | state_machine | [Transitions, guards, shallow history and replay](state-machine.md) |
| binary archives | archive | [Typed records, collections and optional fields](archive.md) |
| handoff | handoff | [SPSC queues, latest values and bounded reservations](handoff.md) |
| graph communities | community | [Modularity, moves, contraction and Louvain clustering](community.md) |
| graph augmentation | graph_augmentation, betweenness_clustering, random_spanning_tree | [Connectivity and planar repairs](graph-augmentation.md), [cuts](betweenness-clustering.md) and [tree sampling](random-spanning-tree.md) |
| bounded selection | bounded_selection, indirected | [Stable copies, fallible sinks and indirect reads](bounded-selection.md) |
| F213–F216 intrusive ordering | intrusive_avl | [AVL hooks, stable insertion, equal ranges and unlinking](intrusive-avl.md) |
| F217–F220 intrusive hashing | intrusive_hash | [Independent hash hooks, unique keys, buckets and rehashing](intrusive-hash.md) |
| F221–F224 graph properties | `property_map` | [Edge, keyed, transformed and composed property maps](property-maps.md) |
| F225–F228 traversal | `zip_adapters`, `shared_traversal`, `indexed_view` | [Padded and three-way zip, shared traversal and indexed projection](zip-adapters.md) |
| F229–F232 byte captures | `byte_regex` | [Numbered groups, captured spans and replacement references](regex-captures.md) |
| F233–F236 JSON edits | `json_edit` | [Immutable JSON replacement, insertion and removal](json-edits.md) |
| F237–F240 URI components | `uri_editor` | [Scheme, authority, path and query setters](uri-editor.md) |
| F241–F244 LF lines | `line_filters` | [Resumable line filters](line-filters.md) |
| F245–F248 Owner rings | `pointer_ring` | [Bounded owners, eviction, rotation and cloning](pointer-ring.md) |
| F249–F252 Hash batches | `hash_map` | [Borrowed insertion, conflict policies, merge and pages](hash-batches.md) |
| F253–F256 Continuous intervals | `continuous_interval` | [Endpoint policies, membership and set operations](continuous-intervals.md) |
| F257–F260 Pairing handles | `addressable_pairing_heap` | [Transferable handles and ownership checks](pairing-handles.md) |
| F261–F264 Composite lookups and edits | `multi_index` | [Tuple prefixes, transactional modification and rollback](index-edits.md) |
| F265–F268 Graphviz | `graphviz`, `graph_output` | [DOT nodes, edges, labels and properties](graphviz.md) |
| F269–F272 GraphML | `graphml`, `graph_output` | [GraphML keys, nodes, edges and documents](graphml.md) |
| F273–F276 INFO | `property_info` | [Bounded INFO reading, escaping and writing](property-info.md) |
| F277–F280 Parser attributes | `parse_attributes` | [Typed captures, tuples, optionals and repetitions](parse-attributes.md) |
| F281–F284 State history | `state_machine` | [Saved paths, selective reset and event-aware entry](state-history.md) |
| F285–F288 Signal delivery | `event_signal` | [Priority changes, one-shot listeners, bounded recursion and deferred removal](signal-delivery.md) |
| F289–F292 Aligned scratch | `alignment`, `aligned_scratch` | [Typed windows, checked layouts, aligned scratch and reuse](aligned-scratch.md) |
| F293–F296 Tuple calls | `tuple_calls` | [Borrowed unpacking, move-only permutations, prefix binding and fused calls](tuple-calls.md) |
| F297–F300 Sample sorting | `sample_sort` | [Sampled splitters, scalar and SIMD histograms, stable distribution and parallel sorting](sample-sort.md) |
| F301–F304 URI authority fields | `uri_editor` | [Encoded user, password, literal host and port edits](uri-fields.md) |
| F305–F308 JSON operations | `json_edit`, `json_batch` | [Pointer add, subtree copy, move and atomic batches](json-operations.md) |
| F309–F312 borrowed span groups | `sliding_windows`, `chunks`, `adjacent_pairs`, `flatten` | [Sliding windows, chunks, adjacent pairs and flattening](span-groups.md) |
| F313–F316 property XML | `unescape_xml`, `XMLLexer`, `read_property_xml`, `write_property_xml` | [Entity decoding, pull tokens and mixed-content XML](property-xml.md) |
| F317–F320 GraphML input | `GraphMLKeys`, `GraphMLNodes`, `GraphMLTopology`, `read_graphml` | [Typed keys, node indexing, edge resolution and GraphML reading](read-graphml.md) |
| F321–F324 borrowed treaps | `IntrusiveTreap`, `TreapNode` | [Intrusive treap hooks, priority insertion, ranges and unlink](intrusive-treap.md) |
| F325–F328 unordered pointer owners | `PointerHashMap`, `HashMap` | [Hash-indexed owners, checked insertion, extraction and transfer](pointer-hash.md) |
| F329–F332 program options | `OptionSchema`, `OptionStyle`, `OptionValues.notify`, `on_option` | [Positionals, implicit values, styles and typed notifications](program-options.md) |
| F333–F336 Graphviz input | `DOTLexer`, `DOTDefaults`, `DOTTopology`, `read_graphviz` | [DOT tokens, scoped defaults, chains and document input](read-graphviz.md) |
| F337–F340 JSON Patch | `json_equal`, `json_test`, `json_decode_patch`, `json_encode_patch` | [Exact decimal equality, test guards and patch wire format](json-patch.md) |
| F341–F344 Windows paths | `WindowsPath`, `WindowsPathError` | [Drive and network roots, components, joining and normalization](windows-path.md) |
| F345–F348 Multi-column zip | `padded_zip_three`, `zip_columns`, `padded_columns`, `project_rows_into`, `project_three_into` | [Padded triples, dynamic columns and bounded projections](zip-adapters.md) |
| F349–F352 Mixed-bound interval sets | `ContinuousIntervalSet`, `count_interval_members` | [Continuous insertion, removal, intersection and membership](continuous-sets.md) |
| F353–F356 Tuple sequences | `TupleSlice`, `tuple_join`, `tuple_pairs`, `tuple_fold`, `TupleFold` | [Heterogeneous subsequences, borrowed joins, paired visits and folds](tuple-sequences.md) |
| F357–F360 Scope guard controls | `ScopeControl`, `on_scope_exit`, `UniqueResource` | [Rearming, initial state, conditions and checked resource replacement](scope.md) |
| F361–F364 Comparator sampling | `SampleOrder`, `OrderedSplitters`, `sample_sort_by` | [Policy-based cuts, counts, stable grouping and sorting](sample-sort.md) |
| F365–F368 Packed growth | `DynamicBitSet` | [Push, pop, append numeric blocks and test for common bits](dynamic-bitset.md) |
| F369–F372 Graph copies | `GraphCopy`, `relabel_graph`, `induced_graph`, `reachable_graph` | [Relabeling, ordered selections, reachable rows and transported properties](graph-copy.md) |
| F373–F376 Option sources | `OptionSchema.environment`, `CommandQuoting`, `split_command_line`, `OptionSchema.help_text` | [Explicit environment pairs, command splitting and option descriptions](program-options.md) |
| F377–F380 Projected owner sets | `PointerKey`, `PointerHashSet` | [Read-only residents, duplicate recovery, extraction and transfer between projections](pointer-hash.md) |
| F381–F384 Property tree edits | `PropertyTree.reverse_children`, `sort_children`, `erase_children`, `clone_subtree` | [Reordering, bulk removal and detached subtree copies](property-tree.md) |
| F385–F388 Regex syntax | `ByteRegex` groups, boundaries, `ignore_case` and `state_limit` | [Noncapturing groups, boundaries, case folding and counts](byte-regex.md) |
| F389–F392 JSON Merge Patch | `json_merge_patch`, `json_merge_all`, `json_merge_diff` | [Value and text merging, ordered plans and generated patches](json-merge.md) |
| F393–F396 Intrusive list order | `IntrusiveLists.reverse`, `rotate`, `merge`, `sort` | [Reversal, rotation, ordered transfer and stable link sorting](intrusive.md) |
| F397–F400 Cartesian ranges | `cartesian_pairs`, `cartesian_triples`, `cartesian_index`, `cartesian_coordinates`, `project_product_into` | [Borrowed products, checked indexing and bounded SIMD projection](cartesian.md) |
| F401–F404 BiMap edits | `BiMap.extract_left`, `extract_right`, `replace_pair`, `swap_partners`, `merge` | [Pair extraction, checked replacement, partner exchange and merge](bimap.md) |
| F405–F408 Cache edits | `LRUCache`, `WeightedLRUCache` | [Live LRU removal, eviction, capacity and weight changes](cache-edits.md) |
| F409–F412 Breadth-first events | `collect_bfs_events`, `bfs_events`, `bfs_predecessors` | [Ordered events, cancellation, depth limits and predecessor witnesses](bfs-events.md) |
| F413–F416 Incremental Base64 | `Base64Encoder`, `Base64Decoder`, `ByteTransform` | [Chunk boundaries, strict diagnostics, alphabets and optional padding](base64.md) |
| F417–F420 Numeric IP prefixes | `IPv4Network`, `IPv6Network` | [Canonical networks, exact text and bounded batch membership](ip-network.md) |
| F421–F424 Composite archives | `ArchivePair`, `ArchiveTuple`, `ArchiveVariant`, `ArchiveTable` | [Field order, wire tags, item budgets and rollback](archive.md) |
| F425–F428 Graphviz ports | `DOTPort`, `DOTEndpoint`, `read_dot_endpoint`, `write_dot_document` | [Port-qualified endpoints, strict updates and flattened output](read-graphviz.md) |
| F429–F431 Windows filename views | `WindowsPath` | [Borrowed filename, parent, stem and extension](windows-path.md) |
| generation and substitution | substitution | [Lazy replacement, generators and indexed views](substitution.md) |
| borrowed ranges | borrowed | [Joining, slicing and projecting pairs](borrowed.md) |
| functions | function_adapters | [Owned function composition and binding](function-adapters.md) |
| sequence construction | sequence_builder | [Bounded generation, repetition and extension](sequence-builder.md) |
| segmented collections | variant_collection | [Contiguous alternatives and typed visits](variant-collection.md) |
| Unicode recovery | stream_text | [Scalar conversion, replacement policies and retry offsets](stream-text.md#f189f192--unicode-recovery) |
| text fields | text_fields | [Quoted paths, directional erasure and filtered joins](text-fields.md) |
| numeric host addresses | ip_address | [IPv4 and IPv6 parsing, octets and output](ip-address.md) |
| time and progress | elapsed_time | [Wall intervals, decimal seconds and a writer display](elapsed-time.md) |
| paths | posix_path | [POSIX components, edits, normalization and relative paths](posix-path.md) |
| byte streams | byte_stream, stream_filters | [Borrowed windows, resumable newline conversion, counters and tees](byte-streams.md) |
| application options | program_options | [Schemas, command lines, configuration and source priority](program-options.md) |
| whole fields | field_conversion, decimal | [Lexical values, typed conversion policies and columns](field-conversion.md) |
| real intervals | real_interval, _exact_products, _compensated | [Outward arithmetic, split division and polynomial bounds](real-intervals.md) |
| color images | color, raster | [Borrowed color rows, grayscale, channel planes and alpha](color.md) |
| ordered properties | property_tree, property_ini, property_json | [Positions, paths and format conversions](property-tree.md) |
| URL editing | url_edit, uri_normalize, uri_resolve | [Ordered edits, normalization and resolution](url-editing.md) |
| graph layout | vertex_property, graph_bandwidth, pseudo_peripheral, cuthill_mckee, graph_wavefront | [Property overlays and sparse ordering](graph-layout.md) |
| graph | graph, graph_algorithms, disjoint_set, rollback_disjoint_set, strongly_connected_components, two_sat, weighted_graph_algorithms, dijkstra_queue, astar, floyd_warshall, maximum_flow, minimum_cost_flow, bipartite_matching, tree_queries | Traversal, connectivity, paths, flows, matching and rooted forests |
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
3. Move graph after heap and ranges. Dijkstra and A* use the Fibonacci and indexed queues and heavy-light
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

The [module inventory](boost.md) uses the [December 21 Boost tree](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c).
The latest [numerical](../prompts/e-numerics.md) and [algorithm](../prompts/f-adapters.md)
plans use the [December 27 reference tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613).
Both use the Boost Software License 1.0. Use Boost 1.93.0 as a release
fallback. Each [comparison](references.md) applies to its recorded revisions.
