# Boost modules in Kiln

[Family counts](../README.md#boost-and-kiln-at-a-glance) use the
[pinned Boost tree](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c/libs).
Each module appears once, grouped by its main use in Kiln. Some Boost
libraries belong to several [upstream categories](boost-categories.md).

**Implemented** means Kiln exposes at least one core operation.
**Related** means the public API solves a nearby problem with a different
contract. **Absent** includes C++ facilities that may never need a Mojo port.
Only the first group contributes to the numerator. The links describe the
supported subset and its limits. See the [inventory procedure](references.md#boost-module-inventory)
for the counting rules and [examples by topic](examples.md) for runnable clients.

## Algorithms, iterators and ranges

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `algorithm`, `range` | Implemented | [Scans](scan.md), [transform scans](range-composition.md#transform-scans), [bounds](bounds.md), [quantifiers, reverse search and prefix checks](sequence-queries.md), [selection](selection.md), [single-pass top k](single-pass-selection.md), [set operations](sorted-sets.md), [lexicographic permutations](range-operations.md), [permutation plans, stable partition, merge and run counts](sequence-rearrangement.md), [KMP](kmp.md), [Horspool](horspool.md), [hex bytes](hex-codec.md), [ASCII trimming](ascii-trim.md), [clipping](numeric-conversion.md#clip-to-an-interval), [splitting](byte-splitting.md), [literal matches and run compression](tokenization.md), [directional erasure and filtered joins](text-fields.md), [Boyer–Moore and replacement](byte-search.md), [stride, filter and transform](lazy-ranges.md), [reverse, index, select neighbors and skip duplicates](range-composition.md), [lazy substitution](substitution.md), [joined spans, slices and field projections](borrowed.md), [stable bounded copies and indirect reads](bounded-selection.md), [windows, chunks, adjacent pairs and flattening](span-groups.md), [multi-column zip and bounded projection](zip-adapters.md#f345--padded-triples) | Cartesian products over heterogeneous ranges |
| `iterator` | Implemented | [Common-prefix zip](lazy-ranges.md#borrowed-positions) and [unary and paired transforms](lazy-ranges.md#independent-simd-lanes), [bounded generation and permutation views](substitution.md), [ordered sinks and borrowed dereferencing](bounded-selection.md#f211--consume-via-callback), [shared ownership and zip adapters](zip-adapters.md), [Cartesian products and SIMD pages](cartesian.md) | Writable shared-container cursors |
| `sort` | Implemented | [Stable integer sort](integer-sort.md), [signed radix scratch](ordering.md), [byte string and floating-point radix order](radix-ordering.md), [external runs and merging](batch-processing.md), [stable numeric and comparator sample sorting](sample-sort.md) | Parallel block merge sort |

## Containers and data structures

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `container` | Implemented | [Static](static-vector.md), [small](small-vector.md) and [stable](blue1/stable_vector.md) vectors, [DeVector](blue1/devector.md), [flat](flat-containers.md) and [ordered](ordered-map-multiset.md) collections, [FlatMultiMap](blue1/flat_multimap.md), [ForwardList](forward-list.md) and [linked deque range transfer](addressable-storage.md) | Allocator policies |
| `circular_buffer` | Implemented | [CircularBuffer](circular-buffer.md) with eviction, [rotation](pointer-ring.md#f247--rotate-either-ring) and borrowed spans, [space-optimized buffer](addressable-storage.md) | Custom allocator policies |
| `unordered` | Implemented | [HashMap and HashSet](scalar-hash-containers.md) with [optional SIMD](hash-probing.md) and [batch operations](hash-batches.md), [HashMultiSet](blue1/hash_multiset.md), [HashMultiMap](hash-multimap.md) | Concurrent maps and sets |
| `bimap`, `multi_index` | Implemented | [BiMap](bimap.md) with [relation edits](bimap.md#f401--extract-a-stored-relation), [ManyToOne](blue1/many_to_one.md), [MultiIndex](multi-index.md) with [composite lookups and rollback](index-edits.md), [RankedMultiMap](blue1/ranked_multimap.md), [RandomAccessIndex](blue1/random_access_index.md), [LRU edits](cache-edits.md) | Arbitrary combinations of indices on one collection |
| `heap` | Implemented | [D-ary, binomial, Fibonacci, pairing and skew heaps](heaps.md), [mutable d-ary handles](blue1/handle_heap.md), [addressable Fibonacci priorities](addressable-storage.md) and [transferable pairing handles](pairing-handles.md) | Stable element references across melds |
| `icl` | Implemented | [Joining sets and maps](interval-algebra.md), [split sets](blue1/split_interval_set.md), [split maps](blue1/split_interval_map.md), [continuous bounds](continuous-intervals.md) and [mixed-bound sets](continuous-sets.md) | Mixed-bound interval maps |
| `dynamic_bitset`, `bloom` | Implemented | [DynamicBitSet](dynamic-bitset.md), [packed growth and overlap](dynamic-bitset.md#f365--grow-by-one-bit), [block import/export](blue1/bit_blocks.md), [rank and select](blue1/bit_select.md), [BloomFilter](blue1/bloom_filter.md), [blocked Bloom keys and packed queries](packed-masks.md#blocked-bloom-membership) | Multiple blocks per key and custom block types |
| `intrusive` | Implemented | [Borrowed record lists, multiple hooks and a queue](intrusive.md), [stable list edits](intrusive.md#f393--reverse-a-list), [AVL multiset](intrusive-avl.md), [independent hash indices](intrusive-hash.md) and [treap with rank and selection](intrusive-treap.md) | Automatic unlink |
| `ptr_container` | Implemented | [Sequences of unique owners, cloning, transfer and sorted maps](pointer-container.md), [owning circular buffers](pointer-ring.md), [unordered maps](pointer-hash.md) and [projected sets](pointer-hash.md#f377--index-an-owner-by-a-projected-key) | Ordered pointer sets |
| `flyweight`, `pool` | Implemented | [Contiguous byte runs, object blocks and generic interning](block-pools.md), [StringPool](blue1/string_pool.md), [SlotArena](blue1/slot_arena.md) | Global factories and custom upstream allocators |
| `assign` | Implemented | [Bounded generation, repetition, extension and fixed-array output](sequence-builder.md) | Associative container insertion |
| `poly_collection` | Implemented | [Typed segments, iteration and stable selection](variant-collection.md) | Runtime type registration |
| `array`, `container_hash`, `hash2` | Absent | — | — |

## Graphs and property maps

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `graph` | Implemented | [Storage](graph-storage.md), [traversal](graph-algorithms.md), [breadth-first events](bfs-events.md), [paths and spanning trees](weighted-graph-algorithms.md), [flow](maximum-flow.md), [matching](blue1/weighted_matching.md), [planarity](blue1/planarity.md), [PageRank](blue1/page_rank.md), [bandwidth, automatic ordering and wavefront](graph-layout.md), [metrics, ordering, coloring and mean cycles](graph-metrics.md), [addressable Dijkstra](addressable-storage.md), [weighted community detection](community.md), [augmentation](graph-augmentation.md), [divisive clustering](betweenness-clustering.md), [sampled trees](random-spanning-tree.md), [Graphviz](graphviz.md) and [GraphML](graphml.md) output, [GraphML input](read-graphml.md), [Graphviz input](read-graphviz.md), [ports and document output](read-graphviz.md#f425--port-separators) and [graph copies](graph-copy.md) | Subgraph endpoints, HTML IDs and nested GraphML graphs |
| `property_map` | Implemented | [Readable and writable vertex maps](graph-layout.md#f033--vertex-properties) with dense or sparse storage and [edge, dictionary, transformed and composed maps](property-maps.md) | Dynamic type-erased maps |
| `graph_parallel`, `property_map_parallel` | Absent | — | — |

## Geometry and images

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `geometry`, `polygon` | Implemented | [Spherical projections](spherical-projections.md), [Spherical paths](spherical-paths.md), [Orthogonal polygon overlays](orthogonal-overlay.md), [RTree](r-tree.md) with [bulk packing](blue1/packed_r_tree.md), [hulls](blue1/convex_hull.md), [convex intersections](blue1/convex_intersection.md), rectangle union [area](blue1/rectangle_union.md), [perimeter](blue1/rectangle_perimeter.md) and [polyline operations](polyline-geometry.md) | Geographic strategies, general polygon overlays |
| `gil` | Implemented | [Grayscale opening](gray-morphology.md), [Affine image sampling](image-sampling.md), [Image derivatives](image-derivatives.md), [Histogram matching and adaptive equalization](intensity.md), [Grayscale rasters](raster.md), [RGB and RGBA views, conversion and planes](color.md) and [image analysis](image-analysis.md) | Image file codecs |

## Statistics, random numbers and mathematics

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `histogram` | Implemented | [Mixed histogram transforms](mixed-transforms.md), [Growing histograms](growing-histograms.md), [Mixed histograms](mixed-histogram.md), [Regular](histogram.md), [variable](blue1/variable_histogram.md), [category](blue1/category_histogram.md), [weighted](blue1/weighted_histogram.md), [dense](blue1/dense_histogram_2d.md) and [sparse](blue1/sparse_histogram_2d.md) 2D bins, [fixed-rank histograms, projections and rebinning](multidimensional-histograms.md) | Simultaneous multi-axis reduction plans |
| `accumulators` | Implemented | [Positive stream means](positive-means.md), [Threshold tails](threshold-tails.md), [Weighted tails](weighted-tails.md), [Running statistics](statistics.md), [window statistics](rolling.md), [profiles](blue1/profile_histogram.md), [P² quantiles](streaming-summaries.md) and [joint, weighted and cumulative markers](quantile-markers.md), [calibrated densities and exact tails](streaming-tails.md), [weighted covariance and higher moments](weighted-moments.md) | Maximum-likelihood tail fits |
| `math` | Implemented | [Haar transforms](haar.md), [Circular transforms](circular-transforms.md), [Exact binomial inference](binomial-inference.md), [Fourier transforms](fourier-transforms.md), [Mixed partial derivatives](mixed-jet.md), [Elliptic complements](elliptic-complements.md), [Alternative expansions and quadrature](alternative-quadrature.md), [Uniform splines and vector curves](uniform-splines.md), [Exact counting](exact-counting.md), [Binary64 steps and diagnostics](float-steps.md), [conditioning and convergence](conditioning.md), [statistics](sample-statistics.md), [mean and sequence tests](inference.md), [regression, rank dependence and model checks](model-checks.md), [signal measurements](signal-metrics.md), [logistic transforms and log-space sums](log-transforms.md), [elementary differences](elementary-differences.md), [distributions](distributions.md) with [positive](positive-distributions.md), [bounded](bounded-distributions.md), [location and scale](location-distributions.md), [inference](inference-distributions.md), [count](count-distributions.md), [extreme](extreme-distributions.md), [noncentral](noncentral-distributions.md) and [specialized](specialized-distributions.md) laws, [gamma ratios and derivatives](gamma-functions.md), [incomplete integrals, quantiles and normal tails](probability-kernels.md), [Lambert W, exponential integrals, zeta and sinc](transcendentals.md), [orthogonal polynomials](orthogonal-bases.md), [Chebyshev approximation, Jacobi polynomials and spherical harmonics](spectral-tools.md), [Bessel and Airy functions](wave-functions.md), [Carlson](carlson.md) and [elliptic functions](elliptic-integrals.md), [interpolation](interpolation.md), [PCHIP, Akima and higher Hermite curves](shape-interpolation.md), [Bézier paths and Catmull–Rom](parametric-curves.md), [periodic and sinc interpolation](cardinal-interpolation.md), [quadrature](quadrature.md), [adaptive and Fourier integration](integration.md), [central differences](numerical-stability.md), [jets and gradient tapes](automatic-differentiation.md), [adaptive differences and smoothing](numerical-differentiation.md), [differential evolution](differential-evolution.md), [bounded minimization and gradient updates](objective-minimization.md), [polynomials](e-series/polynomial.md), [division](e-series/polynomial-divmod.md), [GCD](e-series/polynomial-gcd.md), [Estrin evaluation](e-series/estrin.md), [bracketed roots](root-finding.md), [cubic and quartic roots](real-roots.md), [continued fractions](continued-fractions.md), [adaptive sums and Cohen acceleration](series-summation.md) | Higher-order mixed derivatives and most special functions |
| `random` | Implemented | [Noncentral samplers](noncentral-samplers.md), [Sampling from existing laws](law-sampling.md), [MT19937](e-series/mt19937.md), [SplitMix64 and xoshiro256](random-words.md), [engine adapters](e-series/independent-bits.md), [Sobol](e-series/sobol.md), [Faure](e-series/faure.md), [Niederreiter](e-series/niederreiter.md), [triangle](e-series/triangle-sampler.md), [piecewise constant](e-series/piecewise-constant.md), [piecewise linear](e-series/piecewise-linear.md), [sphere](e-series/sphere.md), [count](count-sampling.md), [gamma and ratio](gamma-sampling.md) and [lifetime and tail](tail-sampling.md) sampling | Additional engine families and mixture samplers |

## Arrays and numerical methods

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `multi_array` | Implemented | [Signed array views](indexed-tensor.md), [Fixed-rank arrays, borrowed slices and permutations](multi-array.md) | General storage-order constructors and iterators |
| `qvm` | Implemented | [Exact fixed matrices](exact-matrix.md), [Fixed vectors](e-series/fixed-vector.md), [matrix views](e-series/static-matrix.md), [small inverses](e-series/small-inverse.md), [quaternions](e-series/quaternion.md) and [SLERP](e-series/slerp.md) | General fixed-size matrix algebra |
| `numeric/ublas`, `numeric/odeint` | Implemented | [Sparse triangular solves](csr-solve.md), [Adaptive Rosenbrock integration](rosenbrock-control.md), [Sparse matrix transforms](sparse-transforms.md), [Dense](dense-matrix.md) and [sparse](sparse-matrix.md) matrices, [compressed vectors](sparse-vector.md), [sparse products](sparse-products.md), [complex compressed rows and adjoints](complex-sparse.md), [transposed bands and triangular solves](banded-triangular.md), [packed symmetric and Hermitian matrices](packed-matrix.md), [tensor contractions](tensor-products.md), [solvers](linear-systems.md), [Dopri5 and velocity Verlet](time-stepping.md), [fixed-step methods](explicit-steps.md), [adaptive integration](adaptive-integration.md) and [symplectic and stiff steps](stiff-steps.md) | Additional stiff solvers |

## Numbers and conversions

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `integer` | Implemented | [GCD and checked LCM](e-series/integer-factors.md), [Bézout coefficients](e-series/bezout.md), [power bounds](e-series/integer-bounds.md), [field masks](e-series/bit-field-masks.md) | General integer type selection |
| `numeric/conversion` | Implemented | [Checked numeric conversions](float-conversion.md), [Checked integer casts, rounding policies and lane errors](numeric-conversion.md) | User-defined numeric types |
| `rational`, `safe_numerics`, `logic` | Implemented | [Reduced fractions and checked integers](checked-values.md), [three-valued logic](packed-masks.md) | User-defined promotion policies |
| `numeric/interval` | Implemented | [Hyperbolic intervals and arctangent](interval-hyperbolic.md), [Interval elementary functions](interval-elementary.md), [Closed intervals, outward rounding, division and Horner bounds](real-intervals.md) | Arcsine, arccosine and inverse hyperbolic functions |
| `units` | Implemented | [Exact affine units](affine-units.md), [Custom dimensions](custom-dimensions.md), [Static SI dimensions, derived quantities, scales and temperature](si-units.md) | Fractional exponents |
| `multiprecision` | Implemented | [Signed integers and exact roots](big-integer.md), [arbitrary-precision fractions](big-rational.md) | Arbitrary-precision floating point |
| `int128` | Implemented | [Wide products](wide-products.md), [Integer text](integer-text.md), [Saturation, rounded quotients, midpoint and byte conversion](integer-128.md) | Checked conversion between signed and unsigned 128-bit groups |
| `ratio` | Implemented | [Reduced constants, arithmetic, order and common ticks](static-ratio.md) | Named SI aliases |
| `decimal` | Implemented | [Decimal special values](decimal-special.md), [Finite decimal64 arithmetic, fused products and adjacent values](decimal64.md) | Decimal32, decimal128 and interchange encodings |

## Strings and parsing

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `static_string` | Implemented | [BoundedString](blue1/bounded_string.md) for bytes | Generic character types |
| `tokenizer` | Implemented | [Escaped lists](byte-splitting.md#escaped-lists) with separate or packed fields, [lazy character and offset tokens](tokenization.md) | Locale-sensitive classes, custom iterator over a stream |
| `regex` | Implemented | [Byte expressions, matching, search and replacement](byte-regex.md), [capture groups and replacement references](regex-captures.md) and [grouping, boundaries, folding and counts](byte-regex.md#f385--noncapturing-groups) | Pattern backreferences |
| `locale` | Related | [UTF validation and transcoding](stream-text.md) | Locale-specific collation and casing |
| `convert`, `lexical_cast` | Implemented | [Whole-field conversions, policies and columns](field-conversion.md) | Locales and arbitrary stream extraction |
| `parser` | Implemented | [Byte grammar composition, matching, splitting and replacement](byte-parser.md), [typed attributes](parse-attributes.md) | Recursive rules |
| `format` | Implemented | [Prepared positional patterns and integer fields](positional-format.md) | Locale and stream state |
| `nowide` | Implemented | [Bounded UTF-8, UTF-16 and UTF-32 conversions](stream-text.md#f189f192--unicode-recovery) and [quoted paths](text-fields.md) | Console and filesystem integration |
| `conversion`, `spirit`, `xpressive` | Absent | — | — |

## Data formats, dates and checksums

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `endian`, `charconv` | Implemented | [Hexadecimal floating point](hex-float.md), [Checked scalar and packed SIMD fields](endian.md), [transactional records](records.md), [finite Float64 decimal conversion](decimal.md), [integer text in bases 2–36](integer-text.md) | Binary16 and extended floating formats |
| `crc` | Implemented | [Streaming CRC and batches of records](crc.md), 8–64 bits | Bit-at-a-time input and narrower checksums |
| `url`, `json` | Implemented | [URI views, paths, query pairs and escapes](url.md), [normalization, resolution and editing](url-editing.md), [URI component setters](uri-editor.md), [authority fields](uri-fields.md), [IPv4 and IPv6 values](ip-address.md), [incremental JSON, document access, pointers and serialization](json.md), [JSON subtree edits](json-edits.md), [transfers and atomic batches](json-operations.md), [JSON Patch](json-patch.md) and [JSON Merge Patch](json-merge.md) | Streaming merge output |
| `property_tree` | Implemented | [Ordered children, paths, INI and JSON](property-tree.md), [INFO](property-info.md), [mixed-content XML](property-xml.md) and [sibling edits and subtree copies](property-tree.md#f381--reverse-the-children-of-one-node) | Namespaces and processing instructions |
| `uuid`, `date_time` | Implemented | [UUID text and bytes](records.md), [Gregorian and ISO week dates](calendar.md), [civil time and ISO timestamps](civil-time.md) | UUID generators, time zones |
| `serialization` | Implemented | [Typed binary records, versions, sequences and optional fields](archive.md), [pairs, tuples, alternatives and dictionaries](archive.md#f421--pairs) | Object tracking, shared references and Boost archive compatibility |

## Concurrency and parallelism

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `atomic`, `lockfree` | Implemented | [Bounded atomic updates, single-producer queues and latest values](handoff.md) | Multiple producers, blocking operations and reclamation |
| `context`, `coroutine`, `coroutine2`, `fiber`, `interprocess`, `mpi`, `thread` | Absent | — | — |

## Networking and services

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `beast` | Related | [Incremental Base64](base64.md) overlaps an internal codec | HTTP and WebSocket protocols |
| `asio` | Implemented | [Numeric IP addresses](ip-address.md) and [canonical prefixes](ip-network.md) | Sockets, executors, scope IDs and name resolution |
| `cobalt`, `mqtt5`, `mysql`, `redis` | Absent | — | — |

## System and application support

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `program_options` | Implemented | [Command-line options, settings and typed values](program-options.md), [styles and typed callbacks](program-options.md#f329--named-positional-arguments), [environment, splitting and help](program-options.md#f373--environment-options-by-prefix) | Command-line response files and grouped help |
| `iostreams` | Implemented | [Byte devices, newline filters, counters and tees](byte-streams.md), [incremental line filters](line-filters.md) | File devices and compression |
| `chrono` | Implemented | [Exact conversions between integer tick periods](civil-time.md) | Host clocks and process time |
| `signals2` | Implemented | [Ordered callbacks, scoped links, blocking and results](event-signal.md), [priorities, one-shot and nested delivery](signal-delivery.md) | Thread-safe calls and stored capturing callbacks |
| `filesystem` | Implemented | [Lexical POSIX paths and relative routes](posix-path.md), [Windows lexical paths](windows-path.md) and [borrowed filename views](windows-path.md#f429--filename) | Directory traversal and file operations |
| `io` | Implemented | [Quoted fields and joins into writers](positional-format.md#quoted-fields) | Stream state preservation |
| `timer` | Implemented | [Wall time, decimal seconds and incremental progress](elapsed-time.md) | Process CPU time and automatic reporting |
| `dll`, `log`, `process`, `stacktrace`, `system`, `winapi` | Absent | — | — |

## Memory and value types

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `align` | Implemented | [Checked offsets and subspans, aligned buffers and arenas](alignment.md), [typed windows, layouts and scratch](aligned-scratch.md) | Allocator adaptors |
| `any`, `optional`, `smart_ptr`, `tuple`, `variant`, `variant2` | Absent | — | — |

## Functions and expressions

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `hof` | Implemented | [Composition, written-order flow, flipping and partial application](function-adapters.md), [variadic unpacking and prefix binding](tuple-calls.md) | Overload sets |
| `bind`, `function`, `function_types`, `functional`, `lambda`, `lambda2`, `local_function`, `openmethod`, `phoenix`, `proto`, `type_erasure`, `yap` | Absent | — | — |

## Generic programming

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `fusion` | Implemented | [Tuple permutations and fused invocation](tuple-calls.md), [slices, joint views, paired visits and folds](tuple-sequences.md) | Associative sequences and lazy transforms |
| `callable_traits`, `concept_check`, `describe`, `foreach`, `hana`, `metaparse`, `move`, `mp11`, `mpl`, `parameter`, `pfr`, `preprocessor`, `static_assert`, `tti`, `type_index`, `type_traits`, `typeof`, `vmd` | Absent | — | — |

## Language support and testing

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `scope` | Implemented | [Exit, success and failure actions and typed resource ownership](scope.md) | Exception counters outside lexical blocks |
| `statechart` | Implemented | [Guarded transitions, single-region hierarchy, shallow history and bounded deferral](state-machine.md), [deep history, reset and event-aware entry](state-history.md) | Orthogonal regions and asynchronous scheduling |
| `assert`, `compat`, `config`, `contract`, `core`, `detail`, `exception`, `headers`, `leaf`, `msm`, `outcome`, `predef`, `scope_exit`, `stl_interfaces`, `test`, `throw_exception`, `utility`, `wave` | Absent | — | — |

## Accelerators and bindings

| Module | Status | Kiln contract | Selected gaps |
|---|---|---|---|
| `compute`, `parameter_python`, `python` | Absent | — | — |

## Other Kiln algorithms

[Fenwick](fenwick-tree.md) and
[segment trees](iterative-segment-tree.md), [wavelet matrices](blue1/wavelet_matrix.md),
[compressed bitmaps](roaring-bitmap.md), [radix maps](blue1/radix_map.md),
[suffix arrays](blue1/suffix_array.md), [2-SAT](scc-two-sat.md),
[sequence alignment](sequences.md), [planning](planning.md),
[iterative solvers](iterative-solvers.md) and [evolutionary search](map-elites.md)
also ship in the same package.
