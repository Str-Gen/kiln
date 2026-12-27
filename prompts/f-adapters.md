# Kiln F169–F208 · Blue0 roadmap

The [previous queue](f-extensions.md) reached F168. See the
[operation index](../docs/roadmap.md#blue0-after-horizon) for reviews.
A plan alone gives no credit toward module coverage.

## Priorities

The December 27, 2026 review compared local headers from the
[inspected Boost tree](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613)
([license](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt))
with Kiln through F168 and E192 and the pinned Mojo standard library.

1. Complete everyday range operations. Reuse Kiln's existing stride,
   transform and selection policies. Compare against standard `map`,
   `filter`, `chain`, spans and explicit loops where they overlap.
   Give a reason for each additional API, such as a borrow, checked
   random access, a one-pass contract or SIMD.
2. Use closures for function adapters and typed storage for collection
   builders. Exercise destruction and captured origins before making
   compile-time dispatch public.
3. Keep Unicode recovery separate from strict transcoding. Expose byte
   consumption, especially for malformed input and a full output buffer.
   Reuse field and URL operations for text processing.
4. Isolate time measurement from formatting and IO. Test with supplied
   ticks before sampling a real clock.
5. Build on graph connectivity, cut and centrality operations. Validate
   witnesses and progress independently of traversal order.

Follow the [shared agreement](shared.md) and [paired workflow](paired.md).
Start each item with a runnable client and failing native tests. Iterate
on named tasks and check frozen waves of four from the built package.
Inspect local headers and extend the queue again after F208.

## Wave 43 · Lazy generation and substitution

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F169 | Pull a bounded stream from a stateful generator. | Check exact invocation counts, move-only results, early exit and repeated exhaustion. | [function_input_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/function_input_iterator.hpp) |
| F170 | Substitute equal elements on demand. | Check untouched sources, nontrivial values and downstream short reads. | [adaptor/replaced](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/replaced.hpp) |
| F171 | Replace on a predicate, with a packed option for independent lanes. | Check predicate order, ragged tails, borrowed and owned inputs. | [adaptor/replaced_if](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/replaced_if.hpp) |
| F172 | Gather through a checked index view. | Allow omissions and aliases. Check invalid indices before access, move-only borrows and mutation. | [permutation_iterator](https://github.com/boostorg/iterator/blob/9340e6ebdf17e487faf990b9d2ec7abd6cbac180/include/boost/iterator/permutation_iterator.hpp) |

## Wave 44 · Borrowed range composition

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F173 | Concatenate two borrowed ranges with indexed access. | Compare traversal to standard chain and test the seam, empty sides and lifetimes. | [join](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/join.hpp) |
| F174 | Bound a strided or reversed view to a logical half-open interval. | Compare each offset with the original, including empty and nested slices. | [adaptor/sliced](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/sliced.hpp) |
| F175 | Project borrowed keys without copying pair values. | Test moving neither field, repeated keys and read-only access. | [adaptor/map](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/map.hpp) |
| F176 | Project values while preserving source mutability. | Exercise move-only payloads and in-place updates without touching keys. | [adaptor/map](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/map.hpp) |

## Wave 45 · Function composition

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F177 | Compose typed transformations from the outside in. | Check differing intermediate types, ownership and call order. | [compose](https://github.com/boostorg/hof/blob/462ccc63df6f7e9d82a1d95afa705e2c9bb91f51/include/boost/hof/compose.hpp) |
| F178 | Chain typed transformations in written order. | Exercise captured state and integration with lazy iterators. | [flow](https://github.com/boostorg/hof/blob/462ccc63df6f7e9d82a1d95afa705e2c9bb91f51/include/boost/hof/flow.hpp) |
| F179 | Exchange binary callback arguments. | Check distinct argument types, asymmetric operations and move-only inputs. | [flip](https://github.com/boostorg/hof/blob/462ccc63df6f7e9d82a1d95afa705e2c9bb91f51/include/boost/hof/flip.hpp) |
| F180 | Bind a leading argument to a binary callback. | Verify captured lifetimes and independent repeated calls. | [partial](https://github.com/boostorg/hof/blob/462ccc63df6f7e9d82a1d95afa705e2c9bb91f51/include/boost/hof/partial.hpp) |

## Wave 46 · Builders for ordered sequences

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F181 | Append repeated copies through a bounded builder. | Check existing prefixes, exact limits and overflowing counts. | [list_inserter](https://github.com/boostorg/assign/blob/ed938773ebdaf8cec5aba034be3d22ab20f6f2d3/include/boost/assign/list_inserter.hpp) |
| F182 | Generate a counted suffix in order. | Check callback counts and move-only elements. | [list_inserter](https://github.com/boostorg/assign/blob/ed938773ebdaf8cec5aba034be3d22ab20f6f2d3/include/boost/assign/list_inserter.hpp) |
| F183 | Extend from single-pass iterators. | Compare successful prefixes and document failure effects. | [list_inserter](https://github.com/boostorg/assign/blob/ed938773ebdaf8cec5aba034be3d22ab20f6f2d3/include/boost/assign/list_inserter.hpp) |
| F184 | Finish a builder as a fixed-size array. | Check exact extent, short and long inputs and cleanup of produced values. | [list_of](https://github.com/boostorg/assign/blob/ed938773ebdaf8cec5aba034be3d22ab20f6f2d3/include/boost/assign/list_of.hpp) |

## Wave 47 · Heterogeneous collections

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F185 | Store a closed choice of types in contiguous, typed segments. | Compare counts and contents by concrete type. Test independent destruction. | [variant_collection](https://github.com/boostorg/poly_collection/blob/c8df709f6eb04c27342bc8e4198269a9e55f726f/include/boost/poly_collection/variant_collection.hpp) |
| F186 | Borrow a segment for indexed updates. | Verify isolation, invalidation and noncopyable values. | [variant_collection](https://github.com/boostorg/poly_collection/blob/c8df709f6eb04c27342bc8e4198269a9e55f726f/include/boost/poly_collection/variant_collection.hpp) |
| F187 | Visit a full collection using per-type callbacks. | Count every visit and check stable order within each segment. | [algorithm](https://github.com/boostorg/poly_collection/blob/c8df709f6eb04c27342bc8e4198269a9e55f726f/include/boost/poly_collection/algorithm.hpp) |
| F188 | Select and remove values using typed predicates. | Test survivor ordering and drops against filtered ordinary lists. | [algorithm](https://github.com/boostorg/poly_collection/blob/c8df709f6eb04c27342bc8e4198269a9e55f726f/include/boost/poly_collection/algorithm.hpp) |

## Wave 48 · Unicode recovery

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F189 | Decode UTF-8 to Unicode scalar values with explicit substitution. | Test malformed sequences, truncations, embedded zeros and valid boundaries. | [convert](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/convert.hpp) |
| F190 | Encode UTF-32 to UTF-8 with substitution. | Check surrogates, out-of-range values and all legal scalars. | [convert](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/convert.hpp) |
| F191 | Decode UTF-16 to UTF-8 with substitution. | Check isolated and adjacent surrogate cases against the precise consumption rule. | [utf/convert](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/utf/convert.hpp) |
| F192 | Recover UTF-8 into caller-owned UTF-16 cells. | Exercise each capacity at a scalar boundary, progress and retries. | [utf/convert](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/utf/convert.hpp) |

## Wave 49 · Fields and quoting

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F193 | Quote a logical path for textual round trips. | Test delimiters, backslashes, embedded zeros and Unicode. | [quoted](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/quoted.hpp) |
| F194 | Read one quoted or unquoted field and report consumption. | Test escape pairs, missing closers, offsets and trailing data. | [quoted](https://github.com/boostorg/nowide/blob/e45509e57f2c2b2afa08b6df538d6933fac60fcd/include/boost/nowide/quoted.hpp) |
| F195 | Erase a selected occurrence from either end of a byte string. | Test overlaps, empty matches, missing occurrences and case folding. | [string/erase](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/erase.hpp) |
| F196 | Join only selected fields. | Check empty accepted fields, nonempty separator and exact predicate counts. | [string/join](https://github.com/boostorg/algorithm/blob/b2ce2859f938e076e39bd35b22cab10c24d9a235/include/boost/algorithm/string/join.hpp) |

## Wave 50 · Numeric URI host values

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F197 | Parse dotted decimal into four octets and a 32-bit value. | Check all byte values, forbidden leading zeros and exact failure positions. | [ipv4_address](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/ipv4_address.hpp) |
| F198 | Write a dotted decimal host to a bounded output span. | Exercise every capacity, unsigned boundaries and round trips. | [ipv4_address](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/ipv4_address.hpp) |
| F199 | Parse full and compressed IPv6 literals into 16 octets. | Test embedded IPv4 and multiple gaps. Cross-check literal validation in URIView. | [ipv6_address](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/ipv6_address.hpp) |
| F200 | Write compressed IPv6 values and mapped IPv4 addresses. | Check longest-run ties, lowercase digits, loopback and round trips. | [ipv6_address](https://github.com/boostorg/url/blob/7129f9c84d21c98bd158a0a08fac357e7f41876c/include/boost/url/ipv6_address.hpp) |

## Wave 51 · Timers and progress

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F201 | Accumulate running and stopped wall time with an injected clock. | Test deterministic traces, zero intervals, reset and read-only queries. | [timer](https://github.com/boostorg/timer/blob/b7f65f09a0975f26cb294eebd8b17e91a5beff3f/include/boost/timer/timer.hpp) |
| F202 | Resume a timer with checked duration addition. | Check backward clocks, overflow and stop/resume equivalence. | [timer](https://github.com/boostorg/timer/blob/b7f65f09a0975f26cb294eebd8b17e91a5beff3f/include/boost/timer/timer.hpp) |
| F203 | Format elapsed wall time at selected precision. | Test carries, repeated fields and boundaries with exact integer ticks. | [timer](https://github.com/boostorg/timer/blob/b7f65f09a0975f26cb294eebd8b17e91a5beff3f/include/boost/timer/timer.hpp) |
| F204 | Render deterministic, incremental progress to a writer. | Check every threshold, large totals, reset and one final newline. | [progress_display](https://github.com/boostorg/timer/blob/b7f65f09a0975f26cb294eebd8b17e91a5beff3f/include/boost/timer/progress_display.hpp) |

## Wave 52 · Graph augmentation and clustering

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F205 | Join components with a minimal set of edges. | Check component count before and after and deterministic representatives. | [make_connected](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/make_connected.hpp) |
| F206 | Augment a connected planar embedding to remove articulation points. | Recompute biconnected components and validate a planar embedding of the augmented graph. | [make_biconnected_planar](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/make_biconnected_planar.hpp) |
| F207 | Split a graph by recomputing edge betweenness after each removal. | Check threshold, callback history, ties and disconnected inputs. | [bc_clustering](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/bc_clustering.hpp) |
| F208 | Sample a spanning tree with a supplied word stream. | Verify parent paths, termination budget and tiny-graph frequencies. | [random_spanning_tree](https://github.com/boostorg/graph/blob/fca983ec9ddb07bfc89c8da391757e09ca95bdfd/include/boost/graph/random_spanning_tree.hpp) |
