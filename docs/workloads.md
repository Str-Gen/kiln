# End-to-end workloads

Use the [two-host protocol](horizon.md#verification-method)
and CPU 3. Report median ns per complete operation (MAD)
across seven batches following two warmup batches. The drivers
validate complete outputs before timing. Memory figures below
cover requested payload and explicit object storage. Exclude
allocator metadata, compiler temporaries and caller-owned results
unless specified.

## C61 · Bounded telemetry reader

Run `pixi run example-telemetry` or `pixi run test-telemetry`.
See [source](../src/datastructures/telemetry.mojo),
[example](../examples/telemetry.mojo), [tests](../tests/test_telemetry.mojo)
and [driver](../benchmarks/telemetry.mojo). This workload combines
[C11 streaming KMP](kmp.md), [C13 finite decimals](decimal.md)
and [RunningStats](statistics.md), the existing native moments
implementation on this branch.

### Format and recovery

`TelemetryReader(limit)` accepts lines of two decimals separated by
one comma, without whitespace. Use LF or CRLF. Count all bytes
before LF, including CR, toward the configurable limit L (default
4,096). A negative limit raises `invalid_limit`. A limit of zero
still recognizes line boundaries. Supply enough storage to
reserve L bytes. The two channels initially contain no samples.

`feed(bytes, emit)` advances the reader by an entire chunk.
Use an ordinary non-raising callback taking a `TelemetryEvent`.
It receives one event per LF, even for empty lines. Empty chunks
have no effect on a live stream. Call `finish(emit)` to submit
any nonempty suffix as a final line, then close. A final CR with
no LF counts as data. Repeated finish calls do nothing. Closed
feeds raise `finished` and Int offset overflow raises
`offset_overflow`, both before processing any bytes.
`reset()` reopens at zero, clears both channels and the pending
line, and retains the allocations. No input view survives.

Each event owns absolute [start,next) offsets including LF if
present. On success `offset` equals next and x,y are the readings.
Failure sets x,y to zero, commits neither observation and resumes
at next. Check length first. On excess bytes report the first
byte above L, even if earlier bytes are malformed. Otherwise
parse the first decimal prefix. Syntax or range failure points
at the field start. Expect a comma at the first unconsumed byte
or end. Parse the second prefix analogously, rejecting any extra
byte at its position. Stage both moment updates on independent
copies. A count or arithmetic failure reports `moment_failure`
at the offending field start. The numerical limitations of
`RunningStats`, including the 2⁵³ count limit, apply per channel.

For example, at L=8 the 41-byte recovery test rejects a missing
second value at 8 and resumes at 9. A bad separator at 10 resumes
at 13, range failure at 13 resumes at 21, trailing data at 24
resumes at 26 and excess length at 34 resumes at 38. The final
unterminated line is accepted.

### State and cost

Split feeds internally into windows of at most 4,096 bytes.
The matcher emits every LF once with an absolute offset.
Between delimiters the buffer holds exactly the first min(L,k)
bytes of the k-byte unfinished line. This follows by appending only
the remaining capacity, then clearing at a delimiter. Compute
length from absolute offsets independently of that buffer. Thus
an overlong line cannot be accepted as its prefix. Immediately
after an event the two summaries are the ordered folds of exactly
the accepted pairs. Both update or neither updates.

`consumed()`, `buffered()` and `moments()` take constant time.
The latter returns independent copies. Copying a reader is an
O(L+1) worst-case snapshot and moving it costs O(1). Reset and
finish take at most O(L+1) work. Over c calls with n bytes the
total processing cost is O(c+n) plus callbacks since each byte is
scanned and copied at most a constant number of times, including
the decimal passes. One chunk can also complete L earlier bytes.
KMP uses a single-byte pattern and prefix entry, plus at most
4,096 Int offsets per window (32,768 live payload bytes). There
is no hit list retained between calls. The pending list reserves
L bytes at construction. A copied list may regrow by doubling
within O(L+1). The two statistics, reader control and decimal
scratch have fixed size. No per-record collection is retained.

### Verification

Check all 478 two-chunk splits of a 477-byte, 43-record stream,
including an empty feed, against pinned `split` and `atof` on
the common grammar and independent two-pass moments. Check all
42 splits of the recovery stream, 8,191 consecutive blank lines
in bulk and one byte at a time, large discarded lines, CR at
the limit, input ownership, snapshot divergence, both moment
failure orders and synthetic offsets ending at Int.max.
Use exact bit and integer comparisons for fields and positions.
For these small well-scaled fixtures allow 10⁻¹² times max(1,|ref|)
on the two-pass summaries to cover sequential rounding. Timed
fixtures also check small exact dyadic sums and sums of squares,
with absolute margins 10⁻¹¹ for means and 10⁻¹⁰ for variances
for up to 4,096 updates. These margins do not apply to arbitrary
ranges or poorly conditioned data.

[Compare](references.md#c61--telemetry-ingestion) complete streams.
At 4,096 rows, variants 0 and 1 use respectively 45,372 and 45,369
clean input bytes (11.08 bytes/row) and copy 41,276 and 41,273
into the pending list over the whole run. Mixed inputs use 44,312
and 44,316 bytes (10.82 bytes/row), copying 39,686 and 39,690.
They reject 1,205 and 1,204 records. These counts include CR where
present. The driver also times constructing an empty reader with
alternating limits 24 and 25, and constructing one per stream.

AMD agreed with the external adapter on 52,320 events including
7,710 rejections. The maximum scaled difference in 36 summary
records was below 8.53×10⁻¹⁴. The external adapter was faster
in all 18 groups. Setup took 40.8 (0.012). Reuse had lower
medians in 15 groups and lost on the 4096-row clean streams at
31 and 4096 bytes and the mixed stream at 31 bytes. These margins
were small. Varying chunk size had a much larger effect.

| Rows, chunk bytes | AMD native | AMD Boost |
|---|---:|---:|
| Clean 8, 1 | 1.93e+03 (1.4) | 259 (0.03) |
| Clean 4096, 1 | 9.46e+05 (4.3e+02) | 1.39e+05 (4.1e+02) |
| Clean 4096, 4096 | 1.94e+05 (2.2e+02) | 8.06e+04 (1.2e+02) |
| Mixed 4096, 31 | 2.53e+05 (2.2e+02) | 7.69e+04 (6.1e+02) |
| Mixed 4096, 4096 | 1.66e+05 (1e+02) | 7.16e+04 (2.1e+02) |

The archived C61 input passed on Intel under the shared lock,
including the sanitizer build. The 52,320 events and 36 summary
records matched the AMD trace. The maximum scaled error against
Boost was below 8.53×10⁻¹⁴. Boost was faster in all 18 groups.
Reuse won 10 of 18 against rebuilding.

## C62 · Selecting JSON fields as chunks arrive

Run `pixi run example-json-fields` or `pixi run test-json-fields`.
See [source](../src/datastructures/json_fields.mojo),
[example](../examples/json_fields.mojo), [tests](../tests/test_json_fields.mojo)
and [driver](../benchmarks/json_fields.mojo).

Give `JSONFieldStream(names, max_depth)` a span of decoded
String keys. A record is the root object (record 0) or an object
directly in a root array (its array index, counting every element).
Other roots are valid and yield no matches. Validate all subtrees
with [C17](json.md), even when no field is selected. Observe
direct members only, emitting every occurrence in source order.
Use exact UTF-8 bytes after decoding escapes, including surrogate
pairs. Do not normalize. The first selector wins among repeated
names. A missing key produces no events. An empty name is valid.
An empty selector list still validates. The depth limit defaults
to 128, rejects negative values and permits scalars at zero.

For each chunk take base = `query.consumed()` before
`query.feed(chunk, emit)`. Each non-raising callback receives
an owned `JSONFieldPart` with integer record and selector
(`field`) indices. Consume `chunk[part.start-base:part.end-base]`.
Concatenate successive parts through `is_final` to obtain exactly
one raw value. This preserves quotes, escapes, nested whitespace
and number spellings. A split can lie inside a UTF-8 scalar or
escape. A number ending at a cut can have an empty final piece
at the beginning of the next chunk. The selector retains no chunk
references. Empty feeds do nothing on an open stream.

Use `finish()` to accept one complete document. A syntactically
valid direct field always has a closing delimiter within the input,
so finish requires no callback. An error closes the stream with
C17's exact offset and can follow already delivered data, including
an unfinished piece. Buffer or stage side effects externally when
whole-document atomicity is required. `reset()` reopens at zero
with the same selection and retained capacity in O(d+m+1) worst
case. Move the state in O(1).

### Invariant and bound

For q names of B total bytes and maximum length m, stably sort
owned name bytes alongside original positions. Use the first
equal element by binary search. Setup costs O(B+1+q log(q+1)(m+1))
worst case and O(1+B+q) space. A matching raw key cannot exceed
6m+2 bytes. Each UTF-8 byte is literal or accounted for by at
most six bytes of escape, including twelve bytes for an escaped
four-byte supplementary scalar. Retain at most that prefix of a
split key. Ignore longer keys after validation. Decode only complete
validated keys within the bound, using C18's decoder.

Track the validator's depth and increment the record index only at
commas directly inside the root array. At record depth, a key
determines the active selector and its colon permits the value to
start. A primitive closes on its complete token. A container closes
on the return to record depth. At a cut emit any still-active raw
suffix from the current chunk, omitting only whitespace before the
value has begun. These disjoint ranges cover the value without
retaining it. This invariant also covers numbers, where the parser
can emit a number and punctuation for the same incoming byte.

For n bytes over c feeds this takes O(c+n log(q+2)) worst-case
time plus callbacks, since each lookup comparison is bounded
by the incoming key length plus one. Scratch beyond the selectors
is O(d+1+m), where d is peak depth. Neither a skipped nor a selected
array adds space proportional to its length. `consumed()` and
`retained_bytes()` cost O(1). The latter counts the inline value
and capacities of name records, name bytes, the pending key and
the C17 parent stack. It excludes transient decoding and sort
scratch, old allocation during growth, allocator overhead,
input and callback storage. These are retained capacities,
independent of process RSS.

### Checks and measurement

Exercise every split of mixed records, skipped objects and arrays,
repeated names and duplicate keys, primitive and compound values,
split UTF-8, surrogate and NUL escapes, nonmatching scalar roots
and errors in skipped content. Compare 129 objects at eight chunk
sizes with the C18 tree and C20 JSON Pointer. Compare invalid
inputs at every split to C17 and check a 65,536-byte key, a
65,537-element skipped array and a large selected string.

[Measure](references.md#c62--streamed-object-members) the complete
projection of two unsigned integer members. The native tree path
receives the original contiguous input. The Boost stream parser
accepts chunks and then materializes a tree. Neither tree baseline
provides the fragment interface. Check all results before timing
and compare reused selectors against reconstructing them.

AMD matched all 18,704 emitted triples. Across the storage
probes through 16,384 records, the selector started at 283 bytes
and reached at most 299 retained bytes. On the largest wide
document (2,133,506 input bytes), both chunk sizes reached 297
bytes. The native tree's node array alone reserved 67,108,864
bytes. These figures exclude temporary allocations and external
input and output storage.

Boost had the lower median in all 16 groups. The selector beat
the contiguous native tree in 14. It lost on wide documents with
7-byte chunks at 16 and 1,024 records. At 1,024 the tree took
1,220,000 (1,100). Rebuilding the selector was faster in six
groups, including this one at 1,240,000 (1,600).

| Rows, chunk bytes | AMD native | AMD Boost |
|---|---:|---:|
| Small 16, 7 | 6.12e+03 (5.7) | 4.26e+03 (8.6) |
| Small 1024, 4096 | 3.44e+05 (1.2e+03) | 2.02e+05 (2.7e+02) |
| Wide 1024, 7 | 1.25e+06 (7.4e+02) | 8.44e+05 (3e+02) |
| Wide 1024, 4096 | 1.12e+06 (1.1e+03) | 4.25e+05 (7.7e+02) |

## C63 · Sorted Hermite queries

Use [the interpolation example](../examples/interpolation.mojo)
and `pixi run test-interpolation`. A [C38](interpolation.md) curve
owns three arrays of n binary64 values, 24n payload bytes. Calling
`values_sorted` or `derivatives_sorted` with q borrowed queries
allocates only the result, 8q payload bytes. An empty batch succeeds.
For each query first check finiteness and the closed domain, then
order against its predecessor (`decreasing_query`), then arithmetic.
Errors discard the private output. Neither input changes. No
references escape.

The scalar scan keeps the rightmost knot at most the query, clamped
to the penultimate knot so the upper endpoint has a segment. As
queries never decrease, no skipped interval can be needed again.
The public path advances once and uses exponential search from the
next known qualifying knot if the gap is larger. Follow the bracket
with binary search. On a bitwise repeat, copy the previous answer.
This leaves signed zeros distinct and preserves C38 knot handling.
With gaps gᵢ the cost is O(1+q+Σlog(1+gᵢ)), hence O(1+q+n) worst
case since Σgᵢ≤n. Both paths use constant scratch. Independent C38
lookups cost O(1+q log n).

[Tests](../tests/test_interpolation.mojo) compare cubic values with
pinned `polynomial_evaluate` and slopes with the analytic derivative
at 1,337 points including tripled knots. Compare bits against
individual evaluations on seven grids through 65,537 knots, with
random positive spacing, signed zero, repeated endpoints and sorted
random queries from seed 20261222. Also check unchanged and disjoint
storage, late order failures, error precedence, nonfinite arguments
and intermediate overflow. The pinned math module has no Hermite
batch interface.

[Measure](../benchmarks/interpolation.mojo) sorting checks, output
allocation and evaluation together, excluding query generation and
preflight. Compare against a plain monotone scan, point lookups,
rebuilding C38 per batch and [Boost.Math](references.md#c63--ordered-hermite-evaluation).
The rebuilding path needs another 24n live payload bytes alongside
its input arrays and 8q output. The measurements below are per batch.

AMD agreed with Boost on all 82,100 value and slope pairs.
The public path had a lower median in 9 of 20 external groups,
12 versus a linear scan, 18 versus independent point queries and
20 versus rebuilding. Point queries won on sparse batches at
4,097 and 65,537 knots. At 65,537 the linear scan took
44,000 (210) on spread queries versus 48,300 (55) with exponential
search. On a single query near the end the linear path took
18,200 (5). Setup took 91,158 (155). At this size the three
knot arrays occupy 1,572,888 bytes and a 4,096-query result
occupies 32,768 bytes.

| 65,537 knots | AMD native | AMD Boost |
|---|---:|---:|
| Single | 55 (5) | 35 (0.5) |
| Sparse | 480 (0.5) | 176 (4.5) |
| Spread | 4.83e+04 (55) | 1.54e+05 (2.6e+03) |
| Repeated knots | 7.52e+03 (4.5) | 3.03e+04 (25) |

## C64 · Multiple right-hand sides

[LUFactorization.solve_many](../src/datastructures/dense_matrix.mojo)
borrows a [C45 matrix view](dense-matrix.md) of n rows by k columns
and returns one owned row-major array X satisfying AX ≈ B. Run
`pixi run example-dense-matrix` or `pixi run test-dense-matrix`.
Check the row count before returning empty for either empty axis.
Check the storage product and copy finite entries directly in the
C48 permutation order. Each column now holds PB. Sweep forwards
through unit lower L, then backwards through U. At row i every
contributing row is final for this triangular pass. Subtract its
contribution by fused multiply-add, then divide by the diagonal for
the upper pass. Every column uses the same operation order as C48.
An error discards all output. No factors or inputs change.

Scalar is the default. A positive power-of-two width packs adjacent
independent systems, using only full, unaligned-safe groups from the
private initialized array. No pointer crosses a row boundary. A
scalar tail covers all remaining columns. Reject nonfinite results
including failed lanes. Each solve batch costs O(1+n²k), with
8nk bytes of output and O(width) additional scratch. A reused C48
object has 8n²+8n payload bytes. Rebuilding adds O(n³) work and
another factorization. The column-at-a-time driver uses a temporary
right-hand side and individual returned solution, 16n extra bytes
alongside its final packed output. Conditioning limits from C48
still apply. No corresponding pinned stdlib solver was identified.

[Tests](../tests/test_dense_matrix.mojo) use 60 shapes through
33×65 with reversed, transposed, padded and offset views, NaN
guards and a perturbed reversal matrix (seed 20261222). Require
bitwise equality to k individual solves and between widths
1,2,4,8. Require absolute forward error ≤5×10⁻¹⁴ for these
well-scaled near-permutation fixtures and residual ≤8×10⁻¹⁵n
times |bᵢ|+Σ|aᵢⱼxⱼ|, allowing several dozen rounding units per
term. Also check invalid shapes, input finiteness, lane overflow,
subsequent reuse and zero-by-Int.max. The [driver](../benchmarks/dense_matrix.mojo)
checks constructed solutions before [timing](references.md#c64--batched-substitution)
setup and solve batches separately.

AMD agreed with all 87,234 exact solutions. Scalar batches had
lower medians than uBLAS and rebuilding on all 25 fixtures.
Individual columns won seven, including n=256, k=1 at 39,189
(35). Widths 2, 4 and 8 beat scalar in 10, 14 and 15 groups.
At n=256 setup alone took 2,578,379 (2,093). With 64 columns
the per-column medians were approximately 54,968 including
rebuilding, 39,354 with individual solves, 14,593 with scalar
batches and 5,102 at width eight. The latter batch took
326,527 (536). The factors then use 526,336 bytes and output
131,072. Use individual solves for isolated queries when
appropriate. The default width remains one.

| Columns at n=256 | AMD scalar | AMD Boost |
|---|---:|---:|
| 1 | 1.38e+05 (76) | 2.41e+05 (1.8e+02) |
| 8 | 1.85e+05 (1e+02) | 1.92e+06 (1.7e+03) |
| 17 | 2.91e+05 (1.4e+03) | 4.11e+06 (6.1e+03) |
| 64 | 9.34e+05 (3e+04) | 1.55e+07 (3.8e+03) |

## Intel verification of C62 through C64

All three archived inputs passed under the shared lock, including
the address sanitizer runs. The reference and native traces matched
across hosts. The wave 16 suite passed all 626 TestSuite cases
and the three additional runners. Median comparisons on Intel
used the same workloads and timing boundaries described above.

* C62 matched 18,704 trace rows. Boost won all 16 groups.
  The selector beat the tree in 14 and rebuilding in 12.
* C63 matched 82,100 pairs. Batch queries won 9 of 20 against
  Boost, 13 against a linear scan, 16 against point queries and
  19 against rebuilding.
* C64 matched 87,234 solutions. Scalar batches won all 25 groups
  against uBLAS and rebuilding and 18 against individual solves.
  Width eight beat scalar in 15 groups. At n=256 and k=64 its
  median was 782,459 (1,062) ns versus 3,131,834 (2,456) scalar.
