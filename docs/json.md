# Structured data

Run `pixi run --offline --locked test-json` and
`pixi run --offline --locked example-json`. The [example](../examples/json.mojo)
uses the public package. There is no matching JSON module in the pinned
stdlib. The [native tests](../tests/test_json.mojo) compare shared UTF-8
semantics with String. Boost comparisons are separate processes.

## C17 · Streaming syntax and token offsets

[`JSONValidator`](../src/datastructures/json.mojo) recognizes a single
UTF-8 JSON text across arbitrary borrowed byte chunks. Call `finish` even
after an apparently complete prefix. Use `validate_json` for one-shot
recognition and `json_tokens` for an owned list of token kinds and absolute
half-open byte intervals. The quotes belong to their token. Commas and
colons are explicit. Only the four JSON whitespace bytes are skipped.
For streaming events pass the same callback to each feed and to finish.
Chunks are never retained. Keep the original bytes separately if the
offsets will be used to slice input.

A value is an object, array, string, decimal number, true, false or null.
Numbers follow `-?(0|[1-9][0-9]*)(\.[0-9]+)?([Ee][+-]?[0-9]+)?`
with no conversion or numeric range check. Object keys must be strings.
Duplicate names are legal syntax. Reject comments, trailing commas, BOM,
raw controls, overlong UTF-8, surrogate scalars and unpaired escaped
surrogates. Require a high surrogate escape to be followed immediately
by a low surrogate escape. No Unicode normalization.

### Invariants and limits

Use an explicit stack (CLRS fourth edition §10.1). The state names the
only continuations legal at the current position. On opening a container
save the continuation for its *completed* value and enter its first-child
state. Only a matching closer in the initial or post-value state restores
the saved continuation. The state after a comma requires another member
or element. Thus no empty stack pop, mismatched close or trailing comma
can be accepted. Depth counts open containers. The default is 128,
zero allows only scalars and negative limits fail at construction.

While consuming a primitive, suspend structural decisions. The string
machine tracks remaining UTF-8 continuation bytes or escape digits.
Restrict the second byte for E0, ED, F0 and F4 leads. Low surrogate
escapes are accepted only in the pending-pair state. Word offsets advance
against fixed ASCII spellings. Accept number termination only after a
complete integer, fractional part or exponent. Replay a terminating
delimiter once in the structural machine. No other byte is revisited.
Finish may emit a last number and requires the completed root state
with no lexical work pending.

On error, already delivered events stand, `consumed()` excludes the
offending byte and the stream is closed. Premature end reports the
length. Check offset overflow for the entire supplied chunk before
accepting any of it. Empty feeds on a live stream are inert. Reset
after success or failure, retaining the stack allocation and limit.
The one-shot functions publish results only on full success.

For n bytes in c feeds, O(n+c+1) total time excluding callbacks and
O(d+1) stack storage at maximum depth d. Appending a frame has amortized
constant cost, with O(d+1) worst-case growth. Collecting t tokens adds
O(t) time and space. Native tests compare all 21,845 words of lengths
0…7 over `0[],` with a separate recursive grammar, check token intervals
and typed errors across every cut of the fixed fixtures and compare
3,584 quoted byte sequences with stdlib UTF-8 validation. Check depth
8,192 at and beyond the configured bound, reset after failure, one-byte
feeds and an injected maximum offset. The [external event comparison](references.md#c17--json-events)
excludes punctuation and error positions.

### JSON measurement protocol

Use the [two CPU protocol](horizon.md#verification-method) and native
[driver](../benchmarks/json.mojo). For n = 1, 16, 128 and 1,024 form
compact arrays of n copies of `{"id":12345,"ok":true,"a":"abc\u2603"}`
or `"x\n\"\uD83D\uDE00é"`, n nested arrays around true, and the first
array with the last bracket changed to a brace. The depth limit is 4,096.
Setup and complete output checks precede timing. Use ⌊65536/input bytes⌋
iterations clamped to [4,4096] with two warmup batches and seven measured
batches per configuration. Report medians (MAD) in ns per document.
Compare matched paths within each host. Each table gives selected
workloads. Per-sample output is retained under the ID in profiling.

### Validation results

Reuse stack capacity after warmup. Discard events and time one feed,
or successive 31-byte feeds, through finish including reset. Consume
byte counts or −1 on failure. All 16 paired workloads and the 16
chunked variants agreed in checksums. The Boost run uses one feed and
disables numeric conversion.

| Input | n | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|---:|
| Objects | 1 | 270 (1.8) | 33.7 (0.043) | 75.6 (0.42) | 30.8 (0.043) |
| Objects | 1,024 | 96,600 (1,200) | 30,600 (12) | 72,200 (470) | 27,300 (30) |
| Escapes | 1,024 | 78,100 (5,600) | 17,700 (26) | 82,600 (120) | 16,600 (5.2) |
| Depth | 1,024 | 3,250 (0.94) | 4,270 (2.8) | 4,190 (0.97) | 3,920 (1.3) |
| Malformed | 1,024 | 98,300 (1,500) | 30,600 (22) | 72,400 (310) | 27,100 (10) |

The scalar machine is slower on the string-heavy workloads. Deep nesting
reverses the ordering on Intel only. For 1,024 objects, 31-byte feeds
take 105,000 (1,000) ns on Intel and 85,500 (420) ns on AMD. Short
Intel runs vary sharply with workload order. These data do not establish
a general chunk-size choice.
