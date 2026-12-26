# Kiln (mojo-datastructures)

Kiln is a CPU-first library of data structures and algorithms written in pure
**Mojo 1.3.0**. Import `datastructures`. Boost C++ supplies design references
and independent comparisons. Building and using Kiln requires no Boost installation.

[Quick start](#quick-start) · [Examples by topic](#examples-by-topic) ·
[Roadmap](docs/roadmap.md) · [CPU measurements](docs/algorithm-benchmarks.md) ·
[Public exports](src/datastructures/__init__.mojo)

## Boost and Kiln at a glance

The [pinned Boost tree](https://github.com/boostorg/boost/tree/0a88d6c4156283adb7e9333321bae8c9824a443c/libs)
has **159 modules** under `libs/`. Kiln implements selected operations from
**39**, has related APIs for **7**, and has no dedicated counterpart for **113**.
These counts describe the [public API](src/datastructures/__init__.mojo).
A module can appear here for one operation. Follow the links for contracts,
[comparison scope](docs/references.md) and [how to check the inventory](docs/references.md#boost-module-inventory).

For `accumulators`, [streaming summaries](docs/streaming-summaries.md) now
include P² for one probability. Remaining streaming quantile gaps include
weighted and simultaneous multi-probability estimates.

### Implemented subsets

| Boost module | Available in Kiln | Examples of gaps |
|---|---|---|
| `container` | [Static](docs/static-vector.md), [small](docs/small-vector.md) and [stable](docs/blue1/stable_vector.md) vectors, [DeVector](docs/blue1/devector.md), [flat](docs/flat-containers.md) and [ordered](docs/ordered-map-multiset.md) collections, [FlatMultiMap](docs/blue1/flat_multimap.md), [ForwardList](docs/forward-list.md) | Allocator policies and transfers between lists |
| `circular_buffer`, `static_string` | [CircularBuffer](docs/circular-buffer.md) with eviction and borrowed spans, [BoundedString](docs/blue1/bounded_string.md) for bytes | Space-optimized ring, generic character types |
| `unordered` | [HashMap and HashSet](docs/scalar-hash-containers.md) with [optional SIMD](docs/hash-probing.md), [HashMultiSet](docs/blue1/hash_multiset.md), [HashMultiMap](docs/hash-multimap.md) | Concurrent maps and sets |
| `bimap`, `multi_index` | [BiMap](docs/bimap.md), [ManyToOne](docs/blue1/many_to_one.md), [MultiIndex](docs/multi-index.md), [RankedMultiMap](docs/blue1/ranked_multimap.md), [RandomAccessIndex](docs/blue1/random_access_index.md) | Arbitrary combinations of indices on one collection |
| `heap` | [D-ary, binomial, Fibonacci, pairing and skew heaps](docs/heaps.md), [mutable d-ary handles](docs/blue1/handle_heap.md) | Addressable Fibonacci decrease-key and cascading cuts |
| `icl` | [Joining sets and maps](docs/interval-algebra.md), [split sets](docs/blue1/split_interval_set.md) and [split maps](docs/blue1/split_interval_map.md) | General open and closed endpoint policies |
| `dynamic_bitset`, `bloom` | [DynamicBitSet](docs/dynamic-bitset.md), [block import/export](docs/blue1/bit_blocks.md), [rank and select](docs/blue1/bit_select.md), [BloomFilter](docs/blue1/bloom_filter.md), [blocked Bloom keys and packed queries](docs/packed-masks.md#blocked-bloom-membership) | Multiple blocks per key and custom block types |
| `rational`, `safe_numerics`, `logic` | [Reduced fractions and checked integers](docs/checked-values.md), [three-valued logic](docs/packed-masks.md) | Arbitrary-precision fractions and user-defined promotion policies |
| `algorithm`, `range` | [Scans](docs/scan.md), [transform scans](docs/range-composition.md#transform-scans), [bounds](docs/bounds.md), [quantifiers, reverse search and prefix checks](docs/sequence-queries.md), [selection](docs/selection.md), [single-pass top k](docs/single-pass-selection.md), [set operations](docs/sorted-sets.md), [lexicographic permutations](docs/range-operations.md), [permutation plans, stable partition, merge and run counts](docs/sequence-rearrangement.md), [KMP](docs/kmp.md), [Horspool](docs/horspool.md), [hex bytes](docs/hex-codec.md), [ASCII trimming](docs/ascii-trim.md), [clipping](docs/numeric-conversion.md#clip-to-an-interval), [splitting](docs/byte-splitting.md), [literal matches and run compression](docs/tokenization.md), [Boyer–Moore and replacement](docs/byte-search.md), [stride, filter and transform](docs/lazy-ranges.md), [reverse, index, select neighbors and skip duplicates](docs/range-composition.md) | Lazy substitution |
| `iterator` | [Common-prefix zip](docs/lazy-ranges.md#borrowed-positions) and [unary and paired transforms](docs/lazy-ranges.md#independent-simd-lanes) | Generator and indirect iterators |
| `tokenizer` | [Escaped lists](docs/byte-splitting.md#escaped-lists) with separate or packed fields, [lazy character and offset tokens](docs/tokenization.md) | Locale-sensitive classes, custom iterator over a stream |
| `sort` | [Stable integer sort](docs/integer-sort.md), [signed radix scratch](docs/ordering.md), [byte string and floating-point radix order](docs/radix-ordering.md), [external runs and merging](docs/batch-processing.md) | Parallel sample sort |
| `integer` | [GCD and checked LCM](docs/e-series/integer-factors.md), [Bézout coefficients](docs/e-series/bezout.md), [power bounds](docs/e-series/integer-bounds.md), [field masks](docs/e-series/bit-field-masks.md) | General integer type selection |
| `graph` | [Storage](docs/graph-storage.md), [traversal](docs/graph-algorithms.md), [paths and spanning trees](docs/weighted-graph-algorithms.md), [flow](docs/maximum-flow.md), [matching](docs/blue1/weighted_matching.md), [planarity](docs/blue1/planarity.md), [PageRank](docs/blue1/page_rank.md), [bandwidth, automatic ordering and wavefront](docs/graph-layout.md) | GraphML and Graphviz I/O |
| `property_map` | [Readable and writable vertex maps](docs/graph-layout.md#f033--vertex-properties) with dense or sparse storage | Arbitrary key types and edge property maps |
| `geometry`, `polygon` | [RTree](docs/r-tree.md) with [bulk packing](docs/blue1/packed_r_tree.md), [hulls](docs/blue1/convex_hull.md), [convex intersections](docs/blue1/convex_intersection.md), rectangle union [area](docs/blue1/rectangle_union.md) and [perimeter](docs/blue1/rectangle_perimeter.md) | Geographic strategies, general polygon overlays |
| `histogram` | [Regular](docs/histogram.md), [variable](docs/blue1/variable_histogram.md), [category](docs/blue1/category_histogram.md), [weighted](docs/blue1/weighted_histogram.md), [dense](docs/blue1/dense_histogram_2d.md) and [sparse](docs/blue1/sparse_histogram_2d.md) 2D bins | Arbitrary-dimensional axes |
| `accumulators` | [RunningStats](docs/statistics.md), [window statistics](docs/rolling.md) and [profiles](docs/blue1/profile_histogram.md) | Streaming quantile estimators, composable feature sets |
| `math` | [Statistics](docs/sample-statistics.md), [mean and sequence tests](docs/inference.md), [regression, rank dependence and model checks](docs/model-checks.md), [distributions](docs/distributions.md), [gamma ratios and derivatives](docs/gamma-functions.md), [incomplete integrals, quantiles and normal tails](docs/probability-kernels.md), [Lambert W, exponential integrals, zeta and sinc](docs/transcendentals.md), [orthogonal polynomials](docs/orthogonal-bases.md), [Chebyshev approximation, Jacobi polynomials and spherical harmonics](docs/spectral-tools.md), [Bessel and Airy functions](docs/wave-functions.md), [interpolation](docs/interpolation.md), [PCHIP, Akima and higher Hermite curves](docs/shape-interpolation.md), [Bézier paths and Catmull–Rom](docs/parametric-curves.md), [periodic and sinc interpolation](docs/cardinal-interpolation.md), [quadrature](docs/quadrature.md), [adaptive and Fourier integration](docs/integration.md), [central differences](docs/numerical-stability.md), [jets and gradient tapes](docs/automatic-differentiation.md), [adaptive differences and smoothing](docs/numerical-differentiation.md), [differential evolution](docs/differential-evolution.md), [polynomials](docs/e-series/polynomial.md), [division](docs/e-series/polynomial-divmod.md), [GCD](docs/e-series/polynomial-gcd.md), [Estrin evaluation](docs/e-series/estrin.md), [bracketed roots](docs/root-finding.md), [cubic and quartic roots](docs/real-roots.md), [continued fractions](docs/continued-fractions.md), [adaptive sums and Cohen acceleration](docs/series-summation.md) | Mixed partial derivatives and most special functions |
| `random` | [MT19937](docs/e-series/mt19937.md), [engine adapters](docs/e-series/independent-bits.md), [Sobol](docs/e-series/sobol.md), [Faure](docs/e-series/faure.md), [Niederreiter](docs/e-series/niederreiter.md), [triangle](docs/e-series/triangle-sampler.md), [piecewise constant](docs/e-series/piecewise-constant.md), [piecewise linear](docs/e-series/piecewise-linear.md) and [sphere](docs/e-series/sphere.md) sampling | Gamma, beta and Poisson generators |
| `qvm` | [Fixed vectors](docs/e-series/fixed-vector.md), [matrix views](docs/e-series/static-matrix.md), [small inverses](docs/e-series/small-inverse.md), [quaternions](docs/e-series/quaternion.md) and [SLERP](docs/e-series/slerp.md) | General fixed-size matrix algebra |
| `multi_array` | [Fixed-rank arrays, borrowed slices and permutations](docs/multi-array.md) | Negative strides at arbitrary rank, nonzero index bases |
| `numeric/conversion` | [Checked integer casts, rounding policies and lane errors](docs/numeric-conversion.md) | Floating destinations and user-defined numeric types |
| `numeric/ublas`, `numeric/odeint` | [Dense](docs/dense-matrix.md) and [sparse](docs/sparse-matrix.md) matrices, [sparse products](docs/sparse-products.md), [solvers](docs/linear-systems.md), [Dopri5 and velocity Verlet](docs/time-stepping.md) | Complex sparse products, stiff ODE steppers |
| `crc` | [Streaming CRC and batches of records](docs/crc.md), 8–64 bits | Bit-at-a-time input and narrower checksums |
| `endian`, `charconv` | [Checked scalar and packed SIMD fields](docs/endian.md), [transactional records](docs/records.md), [finite Float64 decimal conversion](docs/decimal.md), [integer text in bases 2–36](docs/integer-text.md) | Other floating formats and hexadecimal floats |
| `uuid`, `date_time` | [UUID text and bytes](docs/records.md), [Gregorian and ISO week dates](docs/calendar.md) | UUID generators, time zones |
| `url`, `json` | [URI views, paths, query pairs and escapes](docs/url.md), [incremental JSON, document access, pointers and serialization](docs/json.md) | Mutable URL builder, arbitrary edits to a JSON tree |

### Related operations

| Boost module | Kiln alternative | Boundary |
|---|---|---|
| `intrusive` | [Red-black](docs/red-black-tree.md), [AVL](docs/avl-tree.md), [splay](docs/splay-tree.md), [scapegoat](docs/scapegoat-tree.md) and [treap](docs/treap.md) sets | Kiln owns the nodes. There are no embedded hooks. |
| `flyweight`, `pool` | [StringPool](docs/blue1/string_pool.md), [SlotArena](docs/blue1/slot_arena.md) | Local string IDs and generational slots, with no generic interning or allocation framework |
| `locale`, `regex` | [UTF validation and transcoding](docs/stream-text.md), [wildcard matching](docs/search-replace.md) | No locale services or regular expression engine |
| `property_tree`, `gil` | [INI parsing](docs/record-formats.md), [grayscale rasters](docs/raster.md) and [image analysis](docs/image-analysis.md) | No general property tree, color model or image file codecs |

### No dedicated Kiln API

Major gaps include lock-free queues and stacks, distributed graphs, arbitrary
precision arithmetic, interval arithmetic, networking and serialization.
Some modules cover C++ language facilities or functions already in Mojo's
standard library. Absence here does not imply a plan to port them.

<details>
<summary>All 113 remaining Boost modules, grouped by area</summary>

| Area | Module paths under <code>libs/</code> |
|---|---|
| Concurrency and distributed graphs | `atomic`, `context`, `coroutine`, `coroutine2`, `fiber`, `graph_parallel`, `interprocess`, `lockfree`, `mpi`, `property_map_parallel`, `thread` |
| Math and number types | `decimal`, `int128`, `multiprecision`, `numeric/interval`, `ratio`, `units` |
| Text and parsing | `conversion`, `convert`, `format`, `lexical_cast`, `nowide`, `parser`, `serialization`, `spirit`, `xpressive` |
| Networking and services | `asio`, `beast`, `cobalt`, `mqtt5`, `mysql`, `redis` |
| System and application support | `chrono`, `dll`, `filesystem`, `io`, `iostreams`, `log`, `process`, `program_options`, `signals2`, `stacktrace`, `system`, `timer`, `winapi` |
| Storage and access | `align`, `any`, `array`, `assign`, `container_hash`, `hash2`, `optional`, `poly_collection`, `ptr_container`, `smart_ptr`, `tuple`, `variant`, `variant2` |
| Functions and expressions | `bind`, `function`, `function_types`, `functional`, `hof`, `lambda`, `lambda2`, `local_function`, `openmethod`, `phoenix`, `proto`, `type_erasure`, `yap` |
| Generic programming | `callable_traits`, `concept_check`, `describe`, `foreach`, `fusion`, `hana`, `metaparse`, `move`, `mp11`, `mpl`, `parameter`, `pfr`, `preprocessor`, `static_assert`, `tti`, `type_index`, `type_traits`, `typeof`, `vmd` |
| Libraries and language support | `assert`, `compat`, `config`, `contract`, `core`, `detail`, `exception`, `headers`, `leaf`, `msm`, `outcome`, `predef`, `scope`, `scope_exit`, `statechart`, `stl_interfaces`, `test`, `throw_exception`, `utility`, `wave` |
| Accelerators and bindings | `compute`, `parameter_python`, `python` |

</details>

**Beyond the Boost mapping** · [Fenwick](docs/fenwick-tree.md) and
[segment trees](docs/iterative-segment-tree.md), [wavelet matrices](docs/blue1/wavelet_matrix.md),
[compressed bitmaps](docs/roaring-bitmap.md), [radix maps](docs/blue1/radix_map.md),
[suffix arrays](docs/blue1/suffix_array.md), [2-SAT](docs/scc-two-sat.md),
[sequence alignment](docs/sequences.md), [planning](docs/planning.md),
[iterative solvers](docs/iterative-solvers.md) and [evolutionary search](docs/map-elites.md)
also ship in the same package.

**Roadmap** · The [C01–C128](docs/horizon.md#components) and
[D01–D128](docs/blue1/horizon_status.md) implementations are integrated.
The [E-series](prompts/e-series.md) has reached E092 of 144.
[Wave function results](docs/e-series/review-wave23.md) cover the latest wave.
Next up are [symmetric integrals](prompts/e-series.md#wave-24--symmetric-integrals).
See [remaining work](docs/roadmap.md#remaining-work) for the distinction
between implemented features and platform verification.

## Quick start

```sh
pixi install --locked
pixi run example-dsu
pixi run test-dsu
```

```mojo
from datastructures import DisjointSet

def main() raises:
    var sets = DisjointSet(5)
    _ = sets.merge(0, 4)
    print(sets.same(0, 4))
```

Run a local file with `pixi run mojo run -I src your_program.mojo`.
Use `pixi run build` to precompile `build/datastructures.mojoc` and
`-I build` to consume it. `pixi run test` runs the full native suite and
`pixi run example` runs every registered example.
For the E-series alone, use `pixi run test-e-series` and `pixi run example-e-series`.
The committed Pixi lock targets Linux x86-64. [Intel and AMD](docs/cross-cpu.md) and
[Apple arm64](docs/e-series/review-wave04.md) results cover the revisions
and workloads listed in those reports.

### Choosing a SIMD width

```mojo
from std.sys import simd_width_of
from datastructures import DynamicBitSet

def main() raises:
    var flags = DynamicBitSet(130, True)
    comptime width = simd_width_of[UInt64]()
    print(flags.count[1](), flags.count[width]())  # 130 130
```

`pixi run example-dynamic-bitset` shows the same choice for an intersection.
A width is a lane count. The compiler specializes each call for its target.
[Timing by width](docs/dynamic-bitset-simd.md) depends on operation and input size.
Check each numerical contract for floating-point options such as
`--fp-mode contract=off`.

## Examples by topic

The [examples directory](examples) contains runnable clients.
[API contracts](docs) give ownership rules, bounds and comparison limits.

<details>
<summary>Searching, sorting and statistics</summary>

[Inclusive and exclusive scans](docs/scan.md) share the range-query monoid
policies. Run `pixi run example-scan` to turn batch lengths into offsets.
Use [lazy ranges](docs/lazy-ranges.md) to feed a filtered transform straight
into a scan. Try `pixi run example-transformed` or `pixi run example-zip-view`.

[Stable integer sorting](docs/integer-sort.md) handles UInt32 and Int32 keys.
Run `pixi run example-integer-sort` for a projected record example.

[RunningStats](docs/statistics.md) tracks mean and variance in constant space.
Run `pixi run example-statistics` for a solver that summarizes every evaluation.
[Paired covariance, weighted observations, rolling variance and P²](docs/streaming-summaries.md)
support independent SIMD lanes. Try `pixi run example-paired-stats`,
`pixi run example-weighted-stats`, `pixi run example-rolling-variance` and
`pixi run example-p-square-quantile`.

[Sorted span searches](docs/bounds.md) return lower, upper and equal-range
offsets. Run `pixi run example-bounds` to find events by timestamp.

[Order statistics and smallest-k selection](docs/selection.md) work in place.
Run `pixi run example-selection` for the fastest ten of a million samples.

[Sorted set operations](docs/sorted-sets.md) preserve duplicate counts.
Run `pixi run example-sorted-sets` for postings and event reconciliation.

[Horspool byte search](docs/horspool.md) falls back to KMP on long near misses.
Run `pixi run example-horspool` for binary and UTF-8 searches.

[Checked binary fields](docs/endian.md) support either byte order at every
whole-byte width from 16 through 64 bits.
Run `pixi run example-endian` to update a length-prefixed record.
[Integer prefixes](docs/integer-text.md) report where the next field begins.
Use `pixi run example-integer-parse` to read a number and
`pixi run example-integer-format` to write it into caller storage.
[Hex](docs/hex-codec.md) turns bytes into ASCII pairs. A
[trimmed span](docs/ascii-trim.md) borrows the original field.

[Streaming CRC](docs/crc.md) supports incremental bytes and independent
records. Run `pixi run example-crc`. [Bulk MT19937](docs/mt19937-bulk.md)
fills a span with the same stream as consecutive scalar draws.
Run `pixi run example-mt19937-bulk`.

[`RegularHistogram`](docs/histogram.md) counts Float64 readings with checked
UInt64 bins, explicit flows and scalar or SIMD bulk fills. Run
`pixi run example-histogram` to convert frequencies into group offsets.

`KMPPattern[T]` and `KMPStringPattern` provide reusable compiled sequence/UTF-8
matching, including overlapping matches and explicit empty-pattern semantics.
See the [KMP contract](docs/kmp.md); run `pixi run example-kmp`.

</details>

<details>
<summary>Queues, vectors and associative containers</summary>

`PriorityQueue[T,before]` adds custom priority ordering over stdlib `BinaryHeap`;
`BoundedQueue[T]` adds fixed-capacity, rejecting FIFO semantics over stdlib
`Deque`. Their [contracts](docs/queue-adapters.md) explain the stdlib overlap
and storage guarantees. Use stdlib directly for ordinary max-heaps and evicting
bounded deques. Run `pixi run example-queue-adapters`.

[`CircularBuffer[T]`](docs/circular-buffer.md) maintains a rolling history.
Append from either end to recover an evicted value, or borrow the history
as two ordered spans. Run `pixi run example-circular-buffer`.

[`StaticVector[T,N]`](docs/static-vector.md) keeps a fixed inline capacity,
supports insertion and indexed removal, and returns a rejected value from
`try_append`. Run `pixi run example-static-vector`.

`SmallVector[T,N]` provides owning inline storage with heap spill, checked
indexing, amortized append, and move-only element support. See the
[contract](docs/small-vector.md), or run `pixi run example-small-vector`.

`FlatSet[T]` and `FlatMap[K,V]` provide sorted owning flat collections with
O(log(n+1)) lookup and O(n+1) worst-case insertion/removal. Duplicate keys
preserve the original representative; queries return owned copies. See the
[contract and validation](docs/flat-containers.md), and run
`pixi run example-flat-containers` or `pixi run test-flat-containers`.

`HashMap[K,V]` and `HashSet[K]` provide owning linear-probing
containers with replacement, lookup, deletion, reserve, independent copies, and
owned snapshots. Expected O(1) lookup/removal and amortized insertion require
well-distributed hashing; tombstones and adversarial worst cases are detailed
in the [contract and validation](docs/scalar-hash-containers.md). Run
`pixi run example-hash-containers`. Choose an optional compile-time width
for [SIMD probing](docs/hash-probing.md) with `pixi run example-hash-probing`.
[HashMultiMap](docs/hash-multimap.md) preserves the order of every value
for a key, including duplicates. Run `pixi run example-hash-multimap`.

[`MultiIndex[Job]`](docs/multi-index.md) owns records once, finds them by
unique ID and walks half-open priority ranges in order. Change either key
with checked replacement. Run `pixi run example-multi-index`.

[`BiMap[L,R]`](docs/bimap.md) gives each key one partner and rejects
conflicting insertions or renames. Run
`pixi run example-bimap` to look up names and IDs.

`DAryHeap`, `BinomialHeap`, `FibonacciHeap`, `PairingHeap`, and `SkewHeap`
provide scalar owning priority queues with compile-time ordering, independent
copies, and donor-emptying merge. Fibonacci exposes the non-addressable subset;
node-heap arena transfer makes public merge linear in donor retained storage,
plus algorithm and growth costs. See [heap contracts](docs/heaps.md).
Run `pixi run test-heaps` or `pixi run example-heaps`.

`IndexedPriorityQueue[T]` supports dense IDs, priority changes,
removal, and deterministic minimum extraction. See [the contract](docs/indexed-priority-queue.md)
and run `pixi run example-indexed-priority-queue`.

</details>

<details>
<summary>Trees, ranges, bitsets and spatial queries</summary>

`ByteTrie[T]` adds uncompressed byte-keyed storage, exact lookup, erase,
lexicographic prefix enumeration and longest-prefix matching. See the
[contract](docs/byte-trie.md), `pixi run example-byte-trie` and
`pixi run test-byte-trie`.

`RoaringBitmap` adds compressed UInt32 membership with sparse array and dense
bitmap containers, insertion/removal, union, intersection, and sorted snapshots.
See the [contract](docs/roaring-bitmap.md) and run
`pixi run example-roaring-bitmap` or `pixi run test-roaring-bitmap`.

`LazySegmentTree[A]` supports composable range updates and ordered range queries
in O(log(n+1)); `IntAffineSum` supplies addition, assignment, and scaling.
`SparseTable[M]` provides O(1) static range queries for idempotent monoids, with
O(n log(n+1)) preprocessing/storage. See [contracts](docs/range-queries.md),
`pixi run example-range-updates`, and `pixi run example-static-ranges`.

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

`AVLTree[T]` provides owning ordered keys, worst-case logarithmic updates,
nonmutating lookup, and lower/upper bounds. See its [contract](docs/avl-tree.md)
and run `pixi run example-avl-tree`.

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

`IntervalSet[T]` joins half-open coverage and supports union, intersection,
difference, and symmetric difference. `IntervalMap[T,P]` combines overlapping
values, splits on assignment/erasure, and joins equal neighbors; its default
policy sums integer contributions and removes zero-valued segments. Both use
sorted scalar storage with O(log(s+1)) point lookup and O(s+1) range mutation.
See [interval algebra](docs/interval-algebra.md) and run
`pixi run example-interval-algebra`.

`IntervalOverlapTree[T]` preserves duplicate records
and supports removal by stable ID. See [the contract](docs/interval-overlap-tree.md)
and run `pixi run example-interval-overlap-tree`.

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

Run the BST example alone with `pixi run example-bst` and its tests with
`pixi run test-bst`.
For the B-tree, use `pixi run example-btree`, `pixi run test-btree`, and
`pixi run test-btree-owned`.
For the balanced tree, use `pixi run example-rbtree` and `pixi run test-rbtree`.
For prefix sums, use `pixi run example-fenwick-tree` and `pixi run test-fenwick-tree`.
For spatial queries, use `pixi run example-ball-tree` and `pixi run test-ball-tree`.

</details>

<details>
<summary>Graphs and connectivity</summary>

`DisjointSet` uses union by size with iterative path compression,
O(n) storage, and O(α(n)) amortized merge/connectivity/size operations. Invalid
IDs raise errors; connectivity queries mutate storage to compress paths.

`RollbackDisjointSet` adds reversible connectivity with union by size,
read-only queries, snapshots and rollback. See [the contract](docs/rollback-disjoint-set.md)
and run `pixi run example-rollback-dsu` or `pixi run test-rollback-dsu`.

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

Use [vertex maps](docs/graph-layout.md) to keep application data separate
from graph storage. For a simple undirected graph, `auto_cuthill_mckee`
chooses a start per component and returns an ordering. Measure any
ordering with `graph_bandwidth` or `graph_wavefront`. Try
`pixi run example-graph-wavefront` to compare two choices on a star.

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

`hopcroft_karp(left_count, right_count, edges)` returns maximum bipartite
matching pairs, mate arrays and a minimum vertex cover using separate dense
partition IDs. Worst-case O((V+E) sqrt(V)+1) time and O(V+E+1) storage. See the
[contract](docs/bipartite-matching.md), `pixi run test-bipartite-matching`,
and `pixi run example-job-assignment`.

`floyd_warshall` builds all-pairs signed distance tables with separate reachability,
path reconstruction and explicit global negative-cycle behavior. See the
[contract](docs/floyd-warshall.md); run `pixi run test-floyd-warshall` or
`pixi run example-floyd-warshall`.

`BinaryLiftingLCA` and `HeavyLightDecomposition` add validated static forest
queries. `HeavyLightTree[M]` supports ordered path/subtree aggregates and point
assignment using SegmentTree; decomposition ranges also work with FenwickTree.
See the [contract](docs/tree-queries.md), `pixi run test-tree-queries`, and
`pixi run example-tree-paths`.

</details>

<details>
<summary>Optimization and search</summary>

`cma_es` adds seeded, unconstrained full-covariance continuous minimization,
with adaptive step size, strict evaluation budgets and owned best results.
See the [contract](docs/cma-es.md) and run `pixi run example-cma-es`.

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

</details>

## Development

See the [project map](docs/kiln.md), [development rules](AGENTS.md),
[original session guide](prompts/README.md) and [comparison references](docs/references.md).
CLRS supplies the algorithmic foundation. Kiln has no Python, C++ or Rust
runtime dependency. Reference sources in `sources/`, scratch work in
`experiments/` and raw measurements in `profiling/` are ignored by Git and
unnecessary for native builds and tests.
