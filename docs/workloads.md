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
