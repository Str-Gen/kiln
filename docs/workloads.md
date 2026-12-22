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
