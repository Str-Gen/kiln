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

## C18 · Owned value trees

[`JSONDocument`](../src/datastructures/json_tree.mojo) accepts one byte
span and a depth limit. The result owns every decoded string and numeric
spelling. It borrows nothing after construction. A stable zero-based node
index denotes a value in this document or an identical deep copy. The
root is 0. Keys themselves have no node. Accessors return indices, scalar
metadata or independent string copies. Moving the document is constant
time. Copying and releasing it visit flat lists, with no recursion through
children.

* `JSONDuplicates.reject` reports the opening quote of the second equal
  decoded key in the same object. `preserve` keeps every pair in order.
  Lookup by name then reports ambiguity for repeated names. Equality is
  on decoded UTF-8 bytes. No case folding or normalization.
* `JSONNumbers.lexeme` accepts arbitrary grammatical numbers. `finite`
  additionally requires successful [binary64 conversion](decimal.md)
  at build time. This allows rounding to a finite nonzero value and
  signed zero from exact zero. A nonzero value rounding to zero or a
  result rounding to infinity is a range error. Always retain the original
  spelling, including exponent and sign. `number` converts on demand
  using the same nearest-even rule.

### Representation and costs

Validate the whole byte span first. Syntax errors therefore take
precedence over policy failures. The construction stack holds open
container indices. Each new value appends exactly one node and, except
for the root, one reference from the current parent. Push its child
list only after linking to the parent. Closing tokens pop one frame.
Consequently nodes are in preorder and every subtree is contiguous.
A key before the colon always names the next new node. Zero or one
member needs only a child count and at most one name comparison.
On the second key create a Dict seeded with the first decoded name
and index before checking for duplicates. Keep the table for all
larger objects, storing a child index or −1 for ambiguity. The absent
sentinel −2 cannot collide with either. UTF-8 runs end at ASCII
boundaries. Four-hex-digit escapes have already been validated and
paired surrogates reconstruct scalars by combining their ten-bit
offsets and adding 65,536. On any failure all scratch lists remain
local and no partially built result escapes.

For b input bytes and v values, retain v node descriptors, v−1 child
indices, a list per container, a Dict per object of size ≥2 and at most one extra
copy of each distinct name per object. Text occupies O(b) bytes.
Construction also holds O(b) tokens and O(depth) stack state. Expected
O(b+1) total work with well-distributed hashes, O((b+1)²) worst case
under collisions (CLRS fourth edition chapter 11). No compiled depth
limit beyond available address space and the caller's guard. Allocation
failure follows the pinned List and Dict runtime.

`len`, `kind`, `child_count` and positional `child` take O(1). Leaves
have zero children. A positional lookup on a leaf reports a type error.
`key` and `text` copy O(k+1) bytes in O(k+1) time for k-byte strings.
`member` takes O(k+1) expected time, O((k+1)(m+1)) worst case in an
m-member object. `number` takes linear time and fixed scratch. Check
the node before type and bounds. Empty containers are valid.

### Tree verification

The independent event generator fixes parent, name, kind and payload
before appending child text. Compare 2,048 documents node by node with
the tree and compare exactly representable quarter fractions with
pinned `atof`. Additional tests cover escaped-equivalent names, repeated
names at different scopes, NUL, non-BMP scalars, signed zero, range
errors, an integer beyond exact binary64 precision, input destruction
and copying. Exercise 4,096 nested arrays, then reject a late duplicate
after that subtree and a large string 32 times. The
[Boost check](references.md#c18--json-trees) compares common decoded
values. Duplicate preservation, lexical spelling, range policy and
internal cleanup are native checks.

### Construction measurements

Validate every field and the complete shape outside timing. Time the
finite mode through release, consuming the root shape. All 16 paired
workloads matched checksums under the [JSON protocol](#json-measurement-protocol).
Times include the token list and name index construction in Mojo.

| Input | n | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|---:|
| Objects | 1 | 586 (3.1) | 102 (0.36) | 550 (4.8) | 103 (0.6) |
| Objects | 1,024 | 392,000 (1,300) | 109,000 (720) | 312,000 (1,400) | 121,000 (420) |
| Escapes | 1,024 | 148,000 (3,500) | 21,600 (41) | 118,000 (120) | 24,100 (40) |
| Depth | 1,024 | 33,600 (350) | 23,000 (40) | 29,600 (200) | 24,700 (19) |
| Malformed | 1,024 | 122,000 (1,100) | 108,000 (420) | 102,000 (110) | 121,000 (300) |

Boost builds these valid trees faster. Late syntax failure skips the
second pass in Mojo and the ordering changes on AMD at n = 1,024.
The extra pass gives deterministic syntax precedence. For callers
needing only syntax or selected events, C17 avoids the tree storage.

## C19 · Resumable output

A [`JSONSerializer`](../src/datastructures/json_serializer.mojo) holds a
safe, immutable Pointer with the document's origin. Construction and
moving the cursor take O(1). The caller must keep the document alive
through the last use. Each `write` borrows a fresh mutable byte span,
fills exactly the shorter of the remaining output and the capacity,
leaves the suffix untouched and returns the count. Zero capacity or
completion does nothing. `done()` becomes true immediately on the final
byte. `reset()` clears the current depth in O(depth+1) while retaining
capacity. Chunks can split multibyte scalars and escapes. Concatenate
bytes before interpreting the result as UTF-8.

Output is compact and in original member order, including preserved
duplicates. Numbers retain their validated spellings. Escape quote,
backslash and the five named controls. Other C0 controls become
lowercase six-byte Unicode escapes. Leave slash and UTF-8 unchanged.
This is serialization of values, with no promise of byte-preserving
whitespace, escape spelling or canonical key ordering.

Each open container stores its type and the number of siblings still
to emit after its current child. An empty container goes straight to
its closer. Enter the first child or move to the next sibling by adding
one to the last preorder index emitted, even after several consecutive
closers. A member emits its name and colon before the same node's
value. The text cursor counts consumed bytes. Before starting another
byte, drain the pending suffix of any escape in reverse storage order.
Only five such bytes need to be held because the leading backslash is
already written. Each transition emits exactly one output byte, with
no lookahead into the output buffer. This gives O(b+c+1) total work for
b bytes in c calls, O(depth+1) space and no whole-text temporary.
Frame growth can add O(depth) to a single call.

Check every capacity from zero to two beyond the fixed fixture lengths,
guard bytes, continuation after moving a partially drained cursor,
reset, all 32 controls, embedded NUL, UTF-8, nested empty values and
noncanonical decimal spellings. Repeat 1,024 generated documents with
capacities cycling from 1 to 31, reparsing and checking event payloads.
A chain 8,193 containers deep drains one byte at a time. The
[Boost trace](references.md#c19--json-output) uses common numeric spellings.

### Output measurements

Use [the JSON protocol](#json-measurement-protocol) on prebuilt trees
and reuse the serializer and one caller buffer. Time reset through
completion with byte counts consumed and output spans kept live.
Compare full output before timing. Objects and escapes use widths
1, 31 and 4,096. Depth uses 31. All 28 paired workloads agreed in
checksum. The table shows n = 1,024, median ns (MAD).

| Input | Width | Intel Mojo | Intel Boost | AMD Mojo | AMD Boost |
|---|---:|---:|---:|---:|---:|
| Objects | 1 | 249,000 (31) | 544,000 (32,000) | 258,000 (190) | 563,000 (1,500) |
| Objects | 31 | 79,700 (810) | 102,000 (560) | 79,600 (1,400) | 63,200 (160) |
| Objects | 4,096 | 76,000 (480) | 59,700 (400) | 68,400 (1,900) | 42,600 (35) |
| Escapes | 31 | 32,700 (260) | 26,200 (24) | 31,000 (410) | 13,000 (7.5) |
| Depth | 31 | 5,980 (130) | 348,000 (1,700) | 5,310 (19) | 155,000 (13) |

The deep input and one-byte object buffers favor the explicit state
machine on these fixtures. Boost wins for objects with large buffers.
For a single object at width 31 the Mojo and Boost medians are 81.2
and 49.4 ns on Intel, 77.3 and 75.1 ns on AMD. The large depth gap
is workload specific. No asymptotic conclusion about Boost follows.

## C20 · JSON Pointer

See [document edits](json-edits.md) for immutable updates using the same pointer syntax.

[`json_pointer(doc, path)`](../src/datastructures/json_pointer.mojo) takes a
plain string pointer and returns the addressed preorder node. The
empty string selects the root. Otherwise require an initial slash.
Preserve empty tokens, including a final empty name. Validate all
escapes before traversing, even beyond an absent member. Each tilde
must introduce 0 (literal tilde) or 1 (literal slash). Decode once,
so `~01` denotes the two characters `~1`. No URI fragment processing
or percent decoding. Object names are exact decoded strings, including
embedded NUL, and must be unique within the current object.

On an array, accept zero or a nonzero digit followed by digits. An
escaped token cannot be a valid index since both escape results are
nondigits. A lone dash is a distinct past-the-end error. Before adding
a digit d to the current value x, require x ≤ ⌊(Int.max−d)/10⌋.
Only then compare the completed index to the child count. On a
scalar, any further token fails. Error offsets are in original UTF-8
bytes. Escape errors point to the tilde, bad index bytes to the first
offending character, and overflow to its first unsafe digit. Empty
index, missing or ambiguous key, scalar, dash and range errors name
the token start. The initial slash error is at zero.

The traversal begins at a valid root. A successful step selects
exactly one existing child, so by induction no internal node lookup
can be out of bounds. A slash or end terminates every token, even
when empty. For p path bytes, maximum token size k and largest
visited object size m, the two passes take O(p+1) expected time or
O((m+1)(p+1)) with hash collisions. Object names need O(k+1) temporary
space. Arrays need O(1). The caller's path and tree remain unchanged.
The resulting index has the same lifetime rules as `child`.

Check every stored path in 2,048 generated trees, all 3,906 keys of
length 0…5 over `a/~01` encoded with stdlib replacements, all indices
0…1,024 and their invalid zero-prefixed forms, and an 8,192-step path.
Fixed tests distinguish empty names, missing values, ambiguous names,
percent signs, multibyte offsets, scalar traversal, Int.max and
overflow. See the [pointer comparison](references.md#c20--json-pointer).

### Pointer measurements

Prebuild inputs and paths. Cycle over the object arrays at n = 1, 16,
128 and 1,024 using 16,384 lookups per batch for each of `/i/id`,
`/i/missing` and `/ix`. Also follow n nested arrays down to a boolean
using one path of n concatenated `/0` tokens, max(64, ⌊65536/n⌋)
times. Check each outcome first and sum 2 for a number, 1 for the
boolean and −1 for errors. Using the same [protocol](references.md#c20--json-pointer),
the following are median ns/lookup (MAD), native / Boost, at n = 1,024.

| Case | Intel | AMD |
|---|---:|---:|
| Hit | 43.3 (0.13) / 11.7 (0.006) | 35.1 (0.063) / 11.8 (0.003) |
| Missing member | 71.7 (0.62) / 14 (0.009) | 63.4 (0.036) / 14.6 (0.029) |
| Invalid index | 43.7 (0.18) / 7.83 (0.002) | 38.5 (0.061) / 9 (0.001) |
| Deep | 3820 (2) / 2470 (28) | 3840 (6.1) / 3340 (1.4) |

Boost was faster on all four large cases. Prevalidation, typed failures
and allocating decoded keys remain costs in the native design. The
timings do not isolate their individual contributions.
