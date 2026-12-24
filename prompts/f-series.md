# Kiln F-series for blue0

The C and D queues are integrated through C128 and D128. Continue with the
first unfinished row below, then [F041–F080](f-continuation.md).
Blue1 owns the [E-series](e-series.md). A row
describes a target. The [implementation index](../docs/roadmap.md) and
the local checkpoint record what actually shipped and where it ran.

## Why this order

The [Boost inventory](../README.md#boost-and-kiln-at-a-glance) and the
[A-series proposals](expansion/blue0.md) were checked against the public
API at `c600d78`. Group probing is the next [SIMD priority](../docs/roadmap.md#track-b-cpu-simd-opportunities).
A multimap closes the gap between a count-only hash multiset and sorted
duplicate keys. Bulk sampling and CRC serve simulation and record processing.
Next come binary interchange, text, permutations and ordering, all useful
without a solver framework or a foreign runtime. Later waves build on these
primitives. Reassess after each group of four using actual callers,
correctness gaps, compile cost and retained storage.

The existing package already covers canonical UUIDs, floating decimal
conversion, JSON strings, integer factors, time stepping and many graph
operations. Leave root solvers, interpolation, inference, probability and
the rest of E to blue1. Recheck proposed work against new exports before
starting it. Keep the public API compact when two rows share a natural
module. Record an overlap and replace it with a genuinely different operation.

## Verification

Follow the [shared agreement](shared.md) and [paired session guide](paired.md).
Use CLRS fourth edition for the relevant invariants and cost model. Begin
with the public example, contract and failing test. Compare scalar and SIMD
on matching inputs. Measure both very small and sustained workloads.
A masked load may only touch live storage. Preserve serial dependencies
inside recurrences and use independent records or columns where available.
A benchmark result applies only to its recorded build and input distribution.

The links below pin actual gitlinks from [Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88)
inspected on 2026-12-23 under the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt).
Check the linked operation and configuration before claiming equivalence.
The comparison protocol and measured revisions belong in
[references](../docs/references.md). No header is a runtime dependency.

## Wave 1 · Hash tables and bulk data

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F001 | Optional SIMD control bytes for HashMap and HashSet. Preserve linear probe order and ownership. | Replay Dict and Set traces, wrap every offset, count key comparisons and measure tiny tables. | [core](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/detail/foa/core.hpp) |
| F002 | HashMultiMap with repeated key-value pairs and an insertion-ordered view per key. Expected amortized O(1) append. | Compare Dict of Lists, including repeated identical pairs. Normalize equivalent-key order for Boost. | [unordered_map](https://github.com/boostorg/unordered/blob/636164f1357cf217374313820a457c31b50fcfc7/include/boost/unordered/unordered_map.hpp) |
| F003 | Fill a span from one MT19937 stream, preserving every draw across refresh boundaries. | Compare the next scalar draw after every split and exact words against Boost.Random. | [mersenne_twister](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/mersenne_twister.hpp) |
| F004 | Streaming CRC with compile-time polynomials, initial remainder, reflection and final XOR. Process several records in lanes. | Check every prefix with bit-at-a-time division, standard check strings, split points and unequal tails. | [crc](https://github.com/boostorg/crc/blob/d547322aa734b37901fa79e7b5e71040d698ce69/include/boost/crc.hpp) |

## Wave 2 · Wire text

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F005 | Encode and decode hex with exact invalid-byte offsets, including mixed case. O(n). | Enumerate byte pairs and malformed positions. Check SIMD interleaving and unaligned starts. | [hex](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/hex.hpp) |
| F006 | Parse signed and unsigned prefixes in bases 2–36 in O(bytes scanned). | Check end positions, minimum values, long overflow, suffixes and decimal stdlib conversions. | [from_chars](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/from_chars.hpp) |
| F007 | Format integers into caller storage in O(digits), without writes on short buffers. | Use repeated division, stdlib decimal strings and sentinel guards for each width and radix. | [to_chars](https://github.com/boostorg/charconv/blob/cca644c37d2b1d39e347fbea0766d0e328d4a6f5/include/boost/charconv/to_chars.hpp) |
| F008 | Borrow a trimmed ASCII span with an explicit whitespace set. O(n) worst case and O(1) scratch. | Walk both ends for all 256 bytes. Test empty and all-space views and pin the C locale. | [trim](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/trim.hpp) |

## Wave 3 · Searching and splitting

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F009 | Split bytes into offsets with an optional compressed separator run. O(n + output). | Check edge empties, repeated delimiters, absent separators and StringSpan on the shared text domain. | [split](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/split.hpp) |
| F010 | Decode an escaped list with configurable quote, escape and delimiter bytes. | Use literal escaped-list fixtures, malformed escapes and trailing empty fields. Contrast with CSV doubled quotes. | [token_functions](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp) |
| F011 | Replace leftmost nonoverlapping byte matches in O(n + pattern + output). | Use a naive cursor and stdlib text replacement, including self-containing replacements. | [replace](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/replace.hpp) |
| F012 | Full Boyer–Moore byte matcher with both shift tables and a bounded-work fallback. | Compare naive search and KMP at every offset, including overlapping periodic matches. | [boyer_moore](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/searching/boyer_moore.hpp) |

## Wave 4 · Sequence rearrangement

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F013 | Validate, invert and apply a gather permutation in place in O(n). | Check cycles, negative and duplicate indices, rollback and move-only payloads. | [apply_permutation](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/apply_permutation.hpp) |
| F014 | Stable two-way partition with one predicate call per element and a split index. | Compare two filtered lists, verify order and count moves, including all-false and all-true. | [stable_partition](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/stable_partition.hpp) |
| F015 | Stable two-span merge to owned output, taking the left record first on ties. | Compare a stable sort of tagged concatenation on aliased, skewed and descending inputs. | [merge](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/merge.hpp) |
| F016 | Compact adjacent equivalent records to representatives with run lengths. | Verify reconstruction, nonadjacent repetitions and custom equivalence. Boost checks only representatives. | [unique_copy](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/unique_copy.hpp) |

## Wave 5 · Ordering and indexes

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F017 | MSD byte-string radix ordering with explicit termination distinct from zero bytes. | Check all small strings, shared prefixes, 0xff and a comparison-sort permutation. | [string_sort](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/string_sort.hpp) |
| F018 | Stable radix ordering of Float32 and Float64 keys with a declared zero and NaN policy. | Sort an independent key model. Restrict external numeric ordering to matching finite keys. | [float_sort](https://github.com/boostorg/sort/blob/efabef7d89b81f6ce6bf84c143942d672b49dea1/include/boost/sort/spreadsort/float_sort.hpp) |
| F019 | Smallest k records from a single-pass source with bounded heap storage. | Compare full stdlib sort and tagged ties. Count consumed items, including k=0. | [partial_sort_copy](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/algorithm/partial_sort_copy.hpp) |
| F020 | Singly linked sequence with constant-time head edits and a checked predecessor cursor. | Use a List trace with stale, moved and foreign cursors plus destructor counts. | [slist](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/slist.hpp) |

## Wave 6 · Streaming summaries

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F021 | Paired online covariance and correlation with mergeable state. | Check two-pass centered products at several scales and split positions. Match denominators. | [covariance](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/covariance.hpp) |
| F022 | Mergeable nonnegative weighted moments with explicit zero-weight policy. | Compare repeated integral weights, weighted two-pass sums and overflow rollback. | [weighted_variance](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/weighted_variance.hpp) |
| F023 | Rolling variance with removal, bounded storage and an error-control strategy. | Recompute every window from scratch for constants, large offsets, spikes and long cycles. | [rolling_variance](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/rolling_variance.hpp) |
| F024 | Constant-space P² streaming quantiles with explicit start-up behavior. | Use marker invariants, fixed-seed rank errors and matching update traces. Avoid exact-quantile claims. | [p_square_quantile](https://github.com/boostorg/accumulators/blob/6bd97b3843f3488af28c18aa9d0f06275b6c6c75/include/boost/accumulators/statistics/p_square_quantile.hpp) |

## Wave 7 · Checked values and masks

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F025 | Reduced signed rational values with checked operations and comparisons. | Use widened cross products, common-factor cancellation, extrema and zero denominators. | [rational](https://github.com/boostorg/rational/blob/421b19c3eaa3fc8019b435faeb02666ad929493b/include/boost/rational.hpp) |
| F026 | Checked fixed-width integer arithmetic with a first-error batch result. | Check exhaustive small widths, signed minima and masked overflow lanes. | [checked_integer](https://github.com/boostorg/safe_numerics/blob/be8f6473d3bbb5c546b0a031a9e78f9ba91579c9/include/boost/safe_numerics/checked_integer.hpp) |
| F027 | Three-valued Boolean columns with separate truth and validity masks. | Exhaust truth tables and compare packed outputs at word tails to scalar tribool. | [tribool](https://github.com/boostorg/logic/blob/9b8703a2d6623405323b892f1d126a6b17ca1651/include/boost/logic/tribool.hpp) |
| F028 | Generic blocked Bloom membership with hash policies and bulk queries. | Count false positives separately, test no false negatives and repeated inserts. Match hash layouts before comparing bits. | [filter](https://github.com/boostorg/bloom/blob/0909b9955e2dc02a0356351a2dfb567d4d5af772/include/boost/bloom/filter.hpp) |

## Wave 8 · Array processing

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F029 | Owned fixed-rank multidimensional arrays with checked shape products and index mapping. | Compare flattened coordinate enumeration, empty axes, rank one, padding and size overflow. | [multi_array](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array.hpp) |
| F030 | Borrowed tensor slices with axis permutations and non-unit positive strides. | Check each mapped offset, mutation visibility and compile failures for escaping borrows. | [view](https://github.com/boostorg/multi_array/blob/a31951fd81aaf02530f3819681b0b79250cde79f/include/boost/multi_array/view.hpp) |
| F031 | Sparse matrix multiplication over CSR rows with sorted, duplicate-free output. | Compare small dense products including empty rows and cancellation. Account for all generated products. | [operation_sparse](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation_sparse.hpp) |
| F032 | Sparse times dense for multiple right-hand sides, vectorizing across contiguous columns. | Compare independent dense products, offset storage, odd shapes and repeated scalar applications. | [operation](https://github.com/boostorg/ublas/blob/212d9b43ad02080bb5a5d8729fcbc2e281516708/include/boost/numeric/ublas/operation.hpp) |

## Wave 9 · Graph layout and access

The preflight at F032 found [D63](../docs/blue1/cuthill_mckee.md)
already supports explicit starts and reversal, and [D34](../docs/blue1/smallest_last.md)
already certifies a smallest-last order. F035 now chooses the starts
automatically. F036 evaluates the wavefront of any order, including
the orders from both existing algorithms. Reuse those implementations
in the examples and regression checks.

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F033 | Readable and writable vertex property maps with dense and sparse storage. | Use two maps on the same topology. Check missing keys, indexed updates and invalidated views. | [property_map](https://github.com/boostorg/property_map/blob/e50f16089854fe0a987f8b10d65c19e69021ff78/include/boost/property_map/property_map.hpp) |
| F034 | Per-vertex spans, bandwidth and Boost profile for a supplied permutation. | Check dense adjacency distances, isolates, invalid permutations and the graph's loop policy. | [bandwidth](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bandwidth.hpp) |
| F035 | Pseudo-peripheral starting vertices for automatic reverse Cuthill–McKee ordering in all components. | Recompute BFS layers and eccentricities, check disconnected inputs, compare exact starts under shared ties. | [sparse_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/detail/sparse_ordering.hpp), [cuthill_mckee_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/cuthill_mckee_ordering.hpp) |
| F036 | Wavefront per position, maximum, mean and RMS for a supplied order. | Count active vertices from every prefix. Use a linear sweep and SIMD prefix sums. Cover degenerate and disconnected inputs. | [wavefront](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/wavefront.hpp) |

## Wave 10 · Lazy range composition

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F037 | Origin-tracked strided views supporting positive stride with a checked start. | Compare literal gathers and empty views, check mutation and stride overflow. | [strided](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/strided.hpp) |
| F038 | Lazy filter over an iterable with a captured predicate and no implicit allocation. | Count calls under partial consumption, use move-only payloads and chained filters. | [filtered](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/filtered.hpp) |
| F039 | Typed lazy transform over an iterable, composing with filters and scans. | Check transform counts and independent output types, short-circuiting and source mutation. | [transformed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/transformed.hpp) |
| F040 | Zip to shortest with borrowed inputs and an explicit unequal-length policy. | Check input consumption, aliasing and exhaustion. Compare only the valid common prefix. | [zip_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/zip_iterator.hpp) |

## After the last row

Continue with [F041–F080](f-continuation.md). At the end of that queue,
repeat the inventory against a fresh Boost HEAD. Rank concrete public gaps
by recurring use, reuse of tested helpers, feasibility of independent
validation and SIMD potential. Extend the roadmap with the next groups,
pin the exact headers and start the first eligible item in the same session.
Keep infrastructure-specific libraries and language emulation below broadly
useful native algorithms unless a concrete consumer changes the priority.
