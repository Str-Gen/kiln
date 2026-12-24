# Kiln F041–F080 · Blue0 roadmap

Continue after the [first forty targets](f-series.md) with the first
unimplemented item below. This list describes intended capabilities.
The [package index](../docs/roadmap.md#blue0-after-horizon) records
the actual implementations and the linked reviews record machine coverage.

## How to choose work

On 2026-12-24 the inventory of 159 Boost modules, Kiln exports through
F040, pinned stdlib, earlier proposals and [blue1's E queue](e-series.md)
were checked against [Boost HEAD](https://github.com/boostorg/boost/tree/ea9b7b148398d3105c94c66dc73d127d55db2f88).
The 54 linked headers in 13 modules match that tree's exact gitlinks.
Use the [Boost Software License 1.0](https://github.com/boostorg/boost/blob/ea9b7b148398d3105c94c66dc73d127d55db2f88/LICENSE_1_0.txt)
and [reference procedure](../docs/references.md) for all comparisons.
The headers and comparison adapters stay under ignored `sources/`.

- **Convert and validate data first.** A checked conversion is reusable
  at every binary, numeric or storage boundary. F026 checks operations
  within a type. Existing endian routines cover individual 16–64 bit
  fields and 24-bit values. Extend these contracts without changing the
  old calls. Reuse F026's mask order and expose the first failing index.
- **Then avoid unnecessary storage and reads.** Quantifiers, partition
  checks, tokenization and transformation serve everyday query and parsing
  code. Reuse the lane predicates and F037–F040 iterators. Test the
  exact number of scalar calls on early exit. Group only independent,
  side-effect-free operations.
- **Extend well-tested building blocks.** Multidimensional histograms
  reuse F029 indexing, graph layout has F033–F036 as a validation layer
  and geometry already has segment and polyline primitives. Keep the
  configuration and URL groups scoped to the existing native parsers.
  The final group needs stronger ownership and mutation proofs.
- Existing ASCII case conversion, joins, duplicate-key maps, explicit
  graph ordering and integer sort cover several older proposals.
  Probability functions and random distribution sampling belong to E.
  Framework emulation and platform services have fewer direct consumers
  in this CPU library. Revisit priorities after each group of four.

## Working through a group

Use [paired mode](paired.md) for a single persistent session or
[blue0 alone](blue0.md) for one independent branch. Follow the
[shared agreement](shared.md). Start each row with a public example,
a failing native check and a contract including invalidation and error
precedence. Verify the pinned stdlib overlap. Use CLRS fourth edition
for loop invariants, binary search, graph and amortization arguments
where applicable. Check exact scalar semantics, then measure SIMD and
trait policies with the same consumed output and the same inputs.
Record any discrepancy and its smallest reproducer. Preserve raw results.
Never run a known-invalid reference case.

## Wave 11 · Numeric conversion and binary records

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F041 | Checked integer conversions across signed and unsigned 8–64 bit types. Provide lane masks and a first-error batch. | Try all 64 type pairs, range endpoints and mixed overflows, using fixed widened comparisons. | [cast](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/cast.hpp), [converter](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/converter.hpp) |
| F042 | Float32 and Float64 to integer conversion with explicit rounding policies. | Test ties, adjacent floats at powers of two, signed zero, subnormals, infinities and NaNs. Never cast an invalid lane. | [converter_policies](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/converter_policies.hpp), [converter](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/converter.hpp) |
| F043 | Range clamping and membership with a comparator and a scalar numeric specialization. | Exercise singleton limits, first violation and NaNs under a stated contract. Compare copy and in-place results. | [clamp](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/clamp.hpp), [is_clamped](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_clamped.hpp) |
| F044 | Bulk little- and big-endian wire fields, including 24, 40, 48 and 56 bits. Extend the existing scalar codec. | Check independent shift/mask packing, sign extension, exact boundaries, partial records and unchanged output on errors. | [endian_load](https://github.com/boostorg/endian/blob/4bffdf3defc2836409e72622066a40d8396088ae/include/boost/endian/detail/endian_load.hpp), [endian_store](https://github.com/boostorg/endian/blob/4bffdf3defc2836409e72622066a40d8396088ae/include/boost/endian/detail/endian_store.hpp) |

## Wave 12 · Early exits on sequences

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F045 | All, any, none and exactly one on iterators and independent lane predicates. | Count pulls for early exits. Check empties and the second match across mask boundaries. | [all_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/all_of.hpp), [any_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/any_of.hpp), [none_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/none_of.hpp), [one_of](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/one_of.hpp) |
| F046 | Reverse search for the last match and the last mismatch. | Compare literal right-to-left enumeration with duplicate targets, offset spans and tails. | [find_backward](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/find_backward.hpp), [find_not](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/find_not.hpp) |
| F047 | Partition boundary for known partitions and first violation for unknown input. | Exhaust small bit patterns. Keep logarithmic lookup separate from validation. | [partition_point](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/partition_point.hpp), [is_partitioned_until](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/is_partitioned_until.hpp) |
| F048 | Sorted prefix length under an ordering and its strict variants. | Check adjacent inversions across groups, equivalent keys and tie behavior with tagged records. | [is_sorted](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx11/is_sorted.hpp) |

## Wave 13 · Tokens without copying

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F049 | Lazy literal match and split ranges with explicit empty-delimiter rules. | Reuse a preprocessed matcher. Compare non-overlapping offsets on periodic and binary strings, and stop early. | [find_iterator](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/find_iterator.hpp), [finder](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/finder.hpp) |
| F050 | Character-set tokenization with both retained and dropped separators. | Exhaust three-state classifications and empty token modes, including leading and trailing separators. | [token_functions](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp), [token_iterator](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_iterator.hpp) |
| F051 | Tokenization by successive field lengths with wrap and partial-last policies. | Check zero lengths, short final records and no-wrap termination against explicit index arithmetic. | [token_functions](https://github.com/boostorg/tokenizer/blob/743082f58e964e7cef353a9678edaae055691ca0/include/boost/token_functions.hpp) |
| F052 | Compress separator runs and trim surrounding runs with predicate policies. | Check exact retained bytes, replacement lengths, all separators, no separators and long seams. | [trim_all](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/trim_all.hpp) |

## Wave 14 · Range composition

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F053 | Inclusive and exclusive transform scans over independent numeric lanes. | Reuse F039 and the monoid scans. Avoid a mapped temporary and compare noncommutative left folds. | [transform_inclusive_scan](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/transform_inclusive_scan.hpp), [transform_exclusive_scan](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/cxx17/transform_exclusive_scan.hpp) |
| F054 | Reversed and indexed views over the borrowed positions of F037. | Check nested strides, origins, writable references and safe index offsets on empty views. | [reversed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/reversed.hpp), [indexed](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/indexed.hpp) |
| F055 | Filter adjacent positions under a binary predicate. | Distinguish the prior input from the prior output. Check first-element rules and group seams. | [adjacent_filtered](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/adjacent_filtered.hpp) |
| F056 | Lazy adjacent duplicate suppression and numeric collection. | Cross-check run heads against F016. Count copies and calls under partial consumption. | [uniqued](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/uniqued.hpp) |

## Wave 15 · Histograms of several coordinates

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F057 | Fixed-rank histograms with per-axis flow bins and checked storage extents. | Reuse array indexing. Compare every coordinate to a tuple dictionary, including all flow combinations. | [histogram](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/histogram.hpp), [multi_index](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/multi_index.hpp) |
| F058 | Batched coordinate filling with a weight or count policy. | Compare repeated updates to the same bin within a vector, floating boundaries and count overflow. | [histogram](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/histogram.hpp), [weight](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/weight.hpp) |
| F059 | Projection onto an ordered subset of axes. | Conserve counts, compare arbitrary axis orders, and reject repeated or invalid axes. | [project](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/project.hpp) |
| F060 | Per-axis cropping and rebinning for multidimensional histograms. | Compare explicit source-to-destination mappings and sums. Distinguish dropped and accumulated mass. | [reduce](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/reduce.hpp), [sum](https://github.com/boostorg/histogram/blob/f9017f94684583eeef80eb230768c932a8a6e76c/include/boost/histogram/algorithm/sum.hpp) |

## Wave 16 · Graph metrics and layouts

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F061 | In-degree, out-degree and degree centrality over directed graph views. | Check a dense multiplicity model with loops, parallel edges, filtered views and isolates. | [degree_centrality](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/degree_centrality.hpp) |
| F062 | Sloan ordering for connected and disconnected simple graphs. | Specify degree ties. Check permutations, priority updates and F036 wavefront against direct scans. | [sloan_ordering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/sloan_ordering.hpp) |
| F063 | Proper edge coloring of simple graphs with at most maximum degree plus one colors. | Validate every incidence and the palette bound on exhaustive small graphs. Compare certificates independently of color labels. | [edge_coloring](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/edge_coloring.hpp) |
| F064 | Minimum and maximum mean cycle with a witness. | Enumerate small cycles independently, cover acyclic cases, ties and negative weights. Compare ratios and validate returned edges. | [howard_cycle_ratio](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/howard_cycle_ratio.hpp) |

## Wave 17 · Polyline geometry

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F065 | Simplification by maximum deviation with a segment-distance policy. | Compare retained indices with a recursive reference and verify segment errors and tie choices. | [simplify](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/simplify.hpp) |
| F066 | Densification under a maximum segment length. | Check original vertices, interpolation, repeated points, output bounds and allocation overflow. | [densify](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/densify.hpp) |
| F067 | Discrete Fréchet distance with rolling row storage. | Exhaust tiny monotone traversals and compare full dynamic programming. Group independent distance calculations. | [discrete_frechet_distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/discrete_frechet_distance.hpp) |
| F068 | Discrete Hausdorff distance in one and both directions. | Compare all point pairs, asymmetric witnesses, duplicates, empty-input policy and blocked reductions. | [discrete_hausdorff_distance](https://github.com/boostorg/geometry/blob/f39de8c30322067d0ed2c99b52ab9a140ea53c66/include/boost/geometry/algorithms/discrete_hausdorff_distance.hpp) |

## Wave 18 · Hierarchical configuration

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F069 | Ordered property tree with values and repeated sibling keys. | Compare a nested-list model, insertion order, copies, invalidated positions and deep destruction. | [ptree](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/ptree.hpp) |
| F070 | Property paths with explicit separator and lookup or insertion rules. | Distinguish missing and empty values. Test repeated keys, empty paths and deep traversal. | [string_path](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/string_path.hpp), [ptree](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/ptree.hpp) |
| F071 | Property tree INI import and export. | Reuse the INI reader. Reject shapes the format cannot express and compare legal round trips. | [ini_parser](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/ini_parser.hpp) |
| F072 | Projection of a parsed JSON document to a property tree and checked writing. | Specify which type information is lost. Test arrays, repeated names and mixed unsupported nodes. | [json_parser](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/json_parser.hpp), [ptree](https://github.com/boostorg/property_tree/blob/7a7b02b09d38c542ff84d10c14eafdabc21105f1/include/boost/property_tree/ptree.hpp) |

## Wave 19 · Editing URL components

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F073 | Normalize encoded components, dot segments, scheme and authority under documented rules. | Preserve reserved delimiters and empty markers. Check idempotence and invalid encodings. | [url_base](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/url_base.hpp) |
| F074 | Append, erase and replace query parameters with duplicate keys. | Compare ordered decoded pairs and encoded forms. Distinguish absent and empty values. | [params_ref](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/params_ref.hpp), [params_encoded_ref](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/params_encoded_ref.hpp) |
| F075 | Append and replace path segments with delimiter escaping. | Verify split-after-encode round trips and the relative first-segment colon rule. | [segments_ref](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/segments_ref.hpp), [segments_encoded_ref](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/segments_encoded_ref.hpp) |
| F076 | Resolve relative references against an absolute base. | Compare path merging and component inheritance on empty, query-only, fragment and network-path references. | [url_base](https://github.com/boostorg/url/blob/3940acdb76ac3ad525aab7bb530477fa916e0ff7/include/boost/url/url_base.hpp) |

## Wave 20 · Mutable storage

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F077 | Double-ended list range transfer with move-only payloads. | Check owner identities, handle invalidation, self-splice and exception safety. State the actual cost across owners. | [list](https://github.com/boostorg/container/blob/4b9cff56a71d530eb17156edb66cea3f33dfd64c/include/boost/container/list.hpp) |
| F078 | Space-optimized circular buffer with distinct logical and reserved capacities. | Exercise growth and contraction hysteresis, both-end eviction, zero capacity and move counts. | [space_optimized](https://github.com/boostorg/circular_buffer/blob/6b36a49b8dd625c77501e71f20bc1bc1189a917d/include/boost/circular_buffer/space_optimized.hpp) |
| F079 | Addressable Fibonacci heap with priority increases in the configured ordering and cascading cuts. | Validate parent links, ranks, root minima and amortization. Check stale handles and compare with a sorted dictionary. | [fibonacci_heap](https://github.com/boostorg/heap/blob/a43cc4b7e7dfa51b4f1c163f3bf29cd785047bd1/include/boost/heap/fibonacci_heap.hpp) |
| F080 | Dijkstra with a selectable addressable queue using an existing graph representation. | Compare with the current shortest path routine and exhaustive small paths. Separate queue overhead and repeated relaxation workloads. | [dijkstra_shortest_paths](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/dijkstra_shortest_paths.hpp) |

## Next inventory

After F080 repeat the header audit. Check both worktrees for completed
ports, compare public operations with the [inventory](../README.md#boost-and-kiln-at-a-glance),
verify that the linked files still belong to the selected revision and
write the next ordered roadmap. Carry forward any unresolved platform
checks with the exact source identities. Start the next useful port
during the same session.
