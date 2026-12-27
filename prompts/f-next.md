# Kiln F081–F120 · Blue0 roadmap

The [previous queue](f-continuation.md) reached F080. The
[package index](../docs/roadmap.md#blue0-after-horizon) records the
implemented groups. Rows here describe intended behavior. The linked
reviews record the scope that passed verification.

## Selection

On December 26, 2026 the review compared all 159 Boost module names,
public Kiln exports through F080 and E112, the [E roadmap](e-series.md)
and the pinned standard library. The links below use local headers from
the module revisions selected by [Boost HEAD](https://github.com/boostorg/boost/tree/6934358351116f9308d3893b63a2f1512dd74613).
Use the [Boost Software License](https://github.com/boostorg/boost/blob/6934358351116f9308d3893b63a2f1512dd74613/LICENSE_1_0.txt)
and [reference procedure](../docs/references.md). Record the actual
revision and comparison domain for each group. Keep adapters in ignored
`sources/` and native checks in the package.

1. Extend checked grayscale storage into color and reuse the numeric
   kernels for enclosures. Both add common CPU operations without a
   file format or global rounding mode dependency.
2. Build strict conversion on the existing prefix readers. Reuse it for
   application options. Keep file and process policy outside the library.
3. Give stream filters and regular expressions explicit memory and
   progress bounds. Neither cluster depends on locale or a C++ runtime.
4. Compose durations with Gregorian dates, then introduce dimensional
   checks that disappear at compilation. Keep these separate from E's
   statistical laws and generators.
5. Tackle storage reclamation and reentrant callbacks last. Test the
   lifetime models before offering new handle APIs. Compare with
   `SlotArena`, `StringPool` and stdlib pointer ownership first.

Follow the [shared agreement](shared.md) and [paired workflow](paired.md).
Start each row with a small example and failing native tests. Spell out
ownership, cost, error precedence and unsupported cases. Reuse direct
stdlib operations when semantics coincide. Iterate on the focused tasks,
then check each group from the package and run the complete suite.
Measure lane widths only for independent work and keep scalar checks.
Review priorities after every four rows. After F120 inspect the local
headers and both branches again before continuing.

## Wave 21 · Color images

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F081 | Interleaved RGB and BGR byte views with checked rows, pixels and crops. | Round-trip padded, offset and bottom-up windows through a nested pixel model. Check mutable and immutable origins. | [image_view_factory](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/image_view_factory.hpp) |
| F082 | Convert RGB to gray and gray to RGB using exact unsigned byte weights. | Compare all channel endpoints, exhaustive byte ramps and awkward row lengths with an integer model. | [color_convert](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/color_convert.hpp) |
| F083 | Split and interleave three independently strided color planes. | Check all channel orders, degenerate shapes, unequal dimensions and independent output ownership. | [planar_pixel_reference](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/planar_pixel_reference.hpp) |
| F084 | Add or remove alpha for straight RGBA using normalized channel multiplication. | Test every byte and alpha pair, transparent and opaque limits and premultiplication before grayscale. | [channel_algorithm](https://github.com/boostorg/gil/blob/9f4045a3cd8925cb66079cb38ef56584927ad1e2/include/boost/gil/channel_algorithm.hpp) |

## Wave 22 · Real interval arithmetic

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F085 | Closed binary64 intervals with empty and unbounded values, containment, hull and intersection. | Enumerate small intervals and sets, signed zero, infinities and NaN policy. | [utility](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/utility.hpp) |
| F086 | Outward enclosures of sums, differences, products and quotients away from zero. | Use exact bounded integers and rational inequalities. Probe underflow, overflow and zero times unbounded endpoints. | [arith](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/arith.hpp) |
| F087 | Split division across zero and enclose square, absolute value and square root. | Compare disconnected results, values touching zero and partial function domains. | [arith2](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/arith2.hpp) |
| F088 | Separate certain from possible comparisons and expose interval polynomial evaluation. | Enumerate all endpoint orderings. Check interval Horner evaluation by exact point substitution and batch agreement. | [explicit](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/compare/explicit.hpp) |

## Wave 23 · Whole-field conversion

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F089 | Strict whole-field integer and Boolean conversion with an optional result. | Compare both signs, limits, embedded zeros, suffixes and Boolean grammar against a decimal digit model. | [try_lexical_convert](https://github.com/boostorg/lexical_cast/blob/e4aed0be65036eb7802bdc09d7e04e61b01a43bd/include/boost/lexical_cast/try_lexical_convert.hpp) |
| F090 | Finite real lexical conversion and round-trip decimal spelling. | Check decimal exponents, subnormals, signed zero, nonfinite policy and complete consumption. | [lexical_cast](https://github.com/boostorg/lexical_cast/blob/e4aed0be65036eb7802bdc09d7e04e61b01a43bd/include/boost/lexical_cast.hpp) |
| F091 | Apply a typed conversion policy with optional, throwing and fallback retrieval. | Test lazy fallback invocation, strict versus trimmed input and first-failure offsets. | [convert](https://github.com/boostorg/convert/blob/6dd61f248aba9e895346bc1c3bacc2ad007bcc9c/include/boost/convert.hpp) |
| F092 | Apply converters to a column of byte ranges with ordered validity and checked output. | Compare scalar results with offset batches. Verify invalid ranges before reading and preserve original field order. | [charconv](https://github.com/boostorg/convert/blob/6dd61f248aba9e895346bc1c3bacc2ad007bcc9c/include/boost/convert/charconv.hpp) |

## Wave 24 · Command-line and configuration options

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F093 | Declare checked long and short option names, value requirements and defaults. | Reject duplicate aliases and incompatible declarations before changing a schema. | [options_description](https://github.com/boostorg/program_options/blob/237118d52d75c3c48fe9c9e5eb913c421c3e55da/include/boost/program_options/options_description.hpp) |
| F094 | Parse a borrowed argument sequence with explicit long, short and positional rules. | Check attached and separate values, grouped switches, aliases, negative values, unknowns and the end marker. | [cmdline](https://github.com/boostorg/program_options/blob/237118d52d75c3c48fe9c9e5eb913c421c3e55da/include/boost/program_options/cmdline.hpp) |
| F095 | Read configuration assignments into the same ordered option representation. | Check section prefixes, repeated entries, empty values, line numbers and legal overlap with the existing INI reader. | [parsers](https://github.com/boostorg/program_options/blob/237118d52d75c3c48fe9c9e5eb913c421c3e55da/include/boost/program_options/parsers.hpp) |
| F096 | Resolve multiple sources with explicit precedence, repetition, required fields and typed retrieval. | Use a simple list oracle. Verify defaults never override explicit values and failures leave no partial map. | [variables_map](https://github.com/boostorg/program_options/blob/237118d52d75c3c48fe9c9e5eb913c421c3e55da/include/boost/program_options/variables_map.hpp) |

## Wave 25 · Byte streams and filters

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F097 | Read and seek bounded byte windows. Write to checked fixed output windows. | Exhaust positions and lengths, short reads, short writes, EOF and no mutation on an invalid seek. | [array](https://github.com/boostorg/iostreams/blob/dacdb3db57e9f372ad575f02a45b5efb439d8889/include/boost/iostreams/device/array.hpp) |
| F098 | Streaming LF, CR and CRLF conversion with explicit finalization. | Compare whole-buffer and every split. Retain a dangling CR until the next block or end. | [newline](https://github.com/boostorg/iostreams/blob/dacdb3db57e9f372ad575f02a45b5efb439d8889/include/boost/iostreams/filter/newline.hpp) |
| F099 | Track line and character counts and detect newline conventions across chunks. | Verify empty lines, unterminated final lines, all transition pairs and count overflow. | [counter](https://github.com/boostorg/iostreams/blob/dacdb3db57e9f372ad575f02a45b5efb439d8889/include/boost/iostreams/filter/counter.hpp) |
| F100 | Copy through a filter or a tee to two sinks with explicit progress and error semantics. | Check arbitrary chunking, sink limits, partial progress and failure on zero forward progress. | [tee](https://github.com/boostorg/iostreams/blob/dacdb3db57e9f372ad575f02a45b5efb439d8889/include/boost/iostreams/tee.hpp) |

## Wave 26 · Byte regular expressions

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F101 | Compile a documented regular subset with byte classes, concatenation, alternation and repetition. | Compare a small language enumerator. Reject unsupported constructs and report original byte offsets. | [basic_regex](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/basic_regex.hpp) |
| F102 | Match a whole byte span with bounded active states and explicit empty-input rules. | Exhaust short strings and patterns. Test long ambiguous repetition without recursive backtracking. | [regex_match](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_match.hpp) |
| F103 | Search for leftmost matches and enumerate nonoverlapping spans with deterministic ties. | Compare a brute-force substring model and prove progress after empty matches. | [regex_search](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_search.hpp) |
| F104 | Replace matched ranges with literal byte sequences and return an owned result. | Check embedded zeros, zero-length matches, deletion, first-only mode and output length limits. | [regex_replace](https://github.com/boostorg/regex/blob/a640597d6e118bf76ca2067b629fa1336f58409a/include/boost/regex/v5/regex_replace.hpp) |

## Wave 27 · Durations and timestamps

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F105 | Convert signed integer durations across exact tick ratios with explicit rounding. | Compare exact integer quotients and remainders for both signs, ties and overflow after cancellation. | [duration](https://github.com/boostorg/chrono/blob/1207f5b403459f3fa2900252edcde9051f904d22/include/boost/chrono/duration.hpp) |
| F106 | Civil time of day and signed microsecond differences with checked day carry. | Exercise midnight, adjacent ticks, invalid fields, negative offsets and whole-day wrap. | [posix_time_duration](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/posix_time/posix_time_duration.hpp) |
| F107 | Combine Gregorian dates and times, shift and difference them, convert epoch offsets. | Compare a serial day model around leap years, the epoch and supported endpoints. | [ptime](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/posix_time/ptime.hpp) |
| F108 | Parse and format basic and extended ISO timestamps with bounded fractional precision. | Round-trip all truncation lengths and leap days. Document the time zone and leap second boundary. | [time_formatters](https://github.com/boostorg/date_time/blob/6248d64ed94916e446c83a038e8c8208ebb262ee/include/boost/date_time/posix_time/time_formatters.hpp) |

## Wave 28 · Dimensioned values

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F109 | Represent SI dimensions at compile time and preserve them in addition and scaling. | Check quantities against scalar arithmetic and reject mismatched addition at compilation. | [quantity](https://github.com/boostorg/units/blob/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units/quantity.hpp) |
| F110 | Combine dimensions in products, ratios and integer powers. | Compile-check inverse identities, dimensionless results and invalid fractional powers. | [derived_dimension](https://github.com/boostorg/units/blob/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units/derived_dimension.hpp) |
| F111 | Provide checked scaled unit conversion using explicit scale factors. | Round-trip length, mass and duration prefixes. Check nonfinite values, conversion direction and extreme factors. | [make_scaled_unit](https://github.com/boostorg/units/blob/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units/make_scaled_unit.hpp) |
| F112 | Distinguish absolute values from differences and handle affine temperature conversion. | Test fixed points and scale-only differences. Reject adding two absolute temperatures. | [absolute](https://github.com/boostorg/units/blob/f39b667d7803a6428d869c0087d92128b1212685/include/boost/units/absolute.hpp) |

## Wave 29 · Pools and interning

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F113 | Reuse fixed-size slots in owned blocks with explicit free and live states. | Compare a free-set oracle. Test occupancy, double free, foreign owner, storage growth and reclamation. | [simple_segregated_storage](https://github.com/boostorg/pool/blob/740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4/include/boost/pool/simple_segregated_storage.hpp) |
| F114 | Manage move-only objects in blocks and release completely empty blocks. | Probe destruction, allocation reuse and handles across block retirement. Compare the existing slot arena before adding a new policy. | [object_pool](https://github.com/boostorg/pool/blob/740c8076f9d02f0216e8f3dbb15d2fd80f67d7f4/include/boost/pool/object_pool.hpp) |
| F115 | Intern immutable generic values in an explicitly owned factory. | Check equal keys, distinct owners, collisions and value lifetime beyond individual handles. | [flyweight](https://github.com/boostorg/flyweight/blob/fcd6671d978652a7debe9e2530021b047d50ae41/include/boost/flyweight/flyweight.hpp) |
| F116 | Reclaim interned entries without live handles under a tracked policy. | Exercise handle copies, moves and reinterning. Check retained object counts and owner teardown. | [refcounted](https://github.com/boostorg/flyweight/blob/fcd6671d978652a7debe9e2530021b047d50ae41/include/boost/flyweight/refcounted.hpp) |

## Wave 30 · Local callbacks and event delivery

| ID | Public capability | Independent check | Boost target |
|---|---|---|---|
| F117 | Connect ordered callbacks to a single-threaded signal and emit in defined order. | Compare an explicit callback list. Check empty signals, group priorities, ties and independent owners. | [signal](https://github.com/boostorg/signals2/blob/e9fc828dd873cc1939a976ad39a585fa57f6c0ff/include/boost/signals2/signal.hpp) |
| F118 | Disconnect by identity and support scoped lifetime. | Test stale keys, repeated disconnect, self-disconnect and owner destruction before a guard. | [connection](https://github.com/boostorg/signals2/blob/e9fc828dd873cc1939a976ad39a585fa57f6c0ff/include/boost/signals2/connection.hpp) |
| F119 | Temporarily block callbacks with nested guards. | Compare counts with a simple blocked-set model through nested scope exit and thrown callbacks. | [shared_connection_block](https://github.com/boostorg/signals2/blob/e9fc828dd873cc1939a976ad39a585fa57f6c0ff/include/boost/signals2/shared_connection_block.hpp) |
| F120 | Combine callback results and define reentrant emission semantics. | Test empty output, short circuit, connection changes between calls and exception propagation. | [optional_last_value](https://github.com/boostorg/signals2/blob/e9fc828dd873cc1939a976ad39a585fa57f6c0ff/include/boost/signals2/optional_last_value.hpp) |
