# Streaming text

[Source](../src/datastructures/stream_text.mojo) ·
[example](../examples/stream_text.mojo) ·
[tests](../tests/test_stream_text.mojo) ·
[driver](../benchmarks/stream_text.mojo)

Run `pixi run example-stream-text` and `pixi run test-stream-text`.
Use the locked compiler with `--fp-mode contract=off`. Spans are
borrowed for each call. There is no normalization or special
handling of NUL, BOM or noncharacters. Scalar positions count
Unicode scalar values, so a combining mark has its own position.

[Timings](horizon.md#verification-method) are median ns per
operation (MAD) on CPU 3, seven batches after two warmups.
Use prebuilt inputs at n=1, 17, 257, 4097, 65539. Unless noted,
alternate two fixtures for max(2,min(4096,⌊65536/n⌋)) calls
per batch. The [appendix](references.md#c77--utf-8-validation)
defines the generators. Memory figures exclude allocator overhead.

## C77 · Strict incremental UTF-8

`UTF8Validator()` starts at zero. The `start=` overload accepts
an absolute nonnegative offset at a scalar boundary. `feed` on
an empty chunk preserves open state, even in a partial scalar.
Check closed state, then offset overflow before mutation.
`invalid_utf8(i)` stops before the first offending byte, including
an illegal continuation. `finish()` succeeds for an empty stream
and reports `truncated_utf8(end)` for a partial scalar. Either a
decoding error or finish closes the validator. Further input or
finish raises `closed()` until `reset()` reopens at zero.

At each byte `consumed()` is the next absolute offset.
`valid_up_to()` ends the last complete scalar and
`scalar_count()` counts those completions. Their byte prefix
is valid by induction. An unfinished scalar carries a partial
value and one to three required continuations. Reject C0, C1
and F5–FF, stray continuations and non-continuations inside a
scalar. Constrain the second byte for E0, ED, F0 and F4 to
exclude overlong values, surrogates and values above U+10FFFF.
All other continuations must lie in 80–BF. Thus any unfinished
prefix can still be extended and completion advances the valid
boundary exactly once. Copies are independent. O(1+b) time
per b-byte chunk, constant state, O(1) other operations.

Check all one- and two-byte inputs against pinned
`StringSpan(from_utf8=...)`, including `UTF8Error.valid_up_to()`.
Split at every offset, including in longer sequences near the
lead-byte limits and long ASCII runs. Check absolute failures,
EOF, reset and overflow separately. The complete-input
Boost.Locale comparison agreed on 196,894 rows per CPU. It covers
validity, count on success and valid prefix on failure. Native
tests establish the precise offending byte and stream lifecycle.

On AMD at n=65539 the whole-buffer path lost to Boost for all three
shapes, as it did at the four smaller sizes. Whole native calls
beat each chunked variant in all 15 groups and the pinned path in
5/15. Prefer the pinned implementation for large contiguous
inputs on this AMD host. On Intel the native whole call also lost
to Boost in all 15 pairs and beat the pinned path in six.

| Fixture at n=65,539 | AMD native | AMD Boost | Intel native | Intel Boost |
|---|---:|---:|---:|---:|
| ASCII | 4.85e+04 (5) | 2.42e+04 (10) | 2.32e+04 (22) | 1.29e+04 (14) |
| Mixed | 1.05e+05 (9.3e+02) | 6.54e+04 (60) | 1.03e+05 (64) | 6.61e+04 (1.8e+02) |
| Malformed | 1.04e+05 (1e+02) | 6.58e+04 (5.2e+02) | 1.03e+05 (90) | 6.7e+04 (2.6e+02) |

## C78 · Bounded UTF transcoding

Pass a complete source, a disjoint initialized destination span
and an optional source unit index to `utf8_to_utf16` or
`utf16_to_utf8`. Indexing is by byte or native UInt16,
respectively. `invalid_start()` outside [0,length] precedes
any write. Start at the end for immediate completion. The index
starts a new decoding sequence, so starting on a continuation
or low surrogate is an error under the default strict policy.
The source suffix must be final, including any truncated tail.

Each step decodes one scalar before testing remaining capacity.
A high surrogate must precede a low one. Together the ten-bit
payloads plus 10000 hex give the unique supplementary value.
C77 checks UTF-8. In `UnicodePolicy.replace` mode consume a lone
surrogate, illegal lead, or longest prefix still extendible to
a legal UTF-8 sequence and emit U+FFFD. In strict mode
`invalid_input` takes precedence over `output_full` at that step.

Compute the required width before encoding any unit. Each
successful step appends exactly one complete encoding and
advances the source by at least one unit. The returned
`TranscodeResult.next` is the absolute first unconsumed index
and `written` is the count in this sink. No other unit changes.
On `output_full` retry at `next` with room for at least two
UTF-16 units or four UTF-8 bytes to guarantee progress on valid
input. No allocations or retained pointers. O(1+consumed units)
time including at most one unsuccessful decode and O(1) space.

Check pinned `chr` and independently computed surrogate values
for every scalar. Guard both ends and retry after every capacity
of a mixed string. Include malformed tails, replacement boundaries
and zero space. [Boost.Locale](references.md#c78--utf-transcoding)
matched all 1,112,064 scalar encodings in both directions and
all 2,048 isolated surrogate failures on both CPUs. Replacement and
sink exhaustion rely on native tests.

Fresh output (n=65539) includes the different allocation and
initialization costs. Boost won all 20 such pairs on each CPU. On AMD native whole
buffer reuse beat fresh allocation and five-unit pages in all
20 groups. For mixed UTF-16 to UTF-8 at this size, reuse took
about 131 µs and paging 227 µs.

| Fixture at n=65,539 | AMD native | AMD Boost | Intel native | Intel Boost |
|---|---:|---:|---:|---:|
| ASCII → UTF-16 | 8.53e+04 (15) | 3.06e+04 (1.4e+02) | 8.01e+04 (4.2e+02) | 3.09e+04 (1.1e+02) |
| ASCII → UTF-8 | 8.62e+04 (35) | 4.07e+04 (1e+03) | 8.28e+04 (1.4e+02) | 2.94e+04 (75) |
| Mixed → UTF-16 | 1.83e+05 (70) | 9.7e+04 (20) | 1.63e+05 (3.6e+02) | 7.43e+04 (3.1e+02) |
| Mixed → UTF-8 | 1.51e+05 (1.8e+04) | 8.93e+04 (8.8e+02) | 1.19e+05 (2.4e+02) | 7.97e+04 (1.6e+02) |

## C79 · Sampled UTF-8 positions

`UTF8Index(data,stride=32)` owns an immutable snapshot. Reject
nonpositive strides before checking the entire input with C77.
For b bytes, n scalars, stride s, allocate b bytes and
8⌈n/s⌉ offset bytes on these hosts. Guard the sample allocation
before multiplying. Construction and deep copies cost O(1+b)
time, with O(1) scratch. Moves, `len`, `sample_count` and
borrowing `bytes()` take O(1). The borrow ends with the owner.

In valid UTF-8 every byte outside 80–BF starts a scalar. Record
every sth such position from zero. For 0≤k<n,
`byte_offset(k)` starts at sample ⌊k/s⌋ and skips k mod s
scalars. Each skip reaches the next lead in at most four bytes.
It cannot run past the last lead because the requested scalar
exists. `scalar(k)` then decodes that scalar to UInt32. Both
take O(1+min(s,n)) worst-case time and constant scratch.
Only `byte_offset(n)` permits the end, returning b even for the
empty index. All other invalid indices raise `out_of_bounds()`.

Compare every position in a 517-scalar string with the pinned
iterator and codepoint slices at seven strides through Int.max.
Mix NUL, combining marks, U+10FFFF and a deterministic sample
(seed 20261222). Clear the source, copy the index, try truncated
and illegal bytes. [Boost.Locale](references.md#c79--scalar-boundaries)
agreed on all 279,664 position and end rows per CPU. This checks
boundaries and values only.

At n=65539 the default stores 2,049 offsets (16,392 bytes)
versus 65,539 (524,312 bytes) at stride one. Construction of
the default on AMD took 75,013 (50) ns for ASCII and 249,857 (231) ns
for mixed. The default won 8/10 lookup groups against pinned
codepoint slices, losing on both singletons. It won only those
two against stride one and all ten against stride 256. The
table shows lookups at n=65539, excluding construction.
Intel had the same win counts for the three comparisons.

| Fixture at n=65,539 | AMD stride 32 | AMD stride 1 | Intel stride 32 | Intel stride 1 |
|---|---:|---:|---:|---:|
| ASCII | 9.69 (0.28) | 5.66 (0.28) | 9.41 (0.16) | 4.91 (0.25) |
| Mixed | 15.3 (0.28) | 7.5 (0.34) | 18.8 (1) | 6.94 (0.47) |

## C80 · Lossless line reader

`LineReader()` works on arbitrary bytes, including malformed
UTF-8. An optional nonnegative `start=` sets the absolute
position. Pass a nonthrowing callback to `feed` and `finish`.
It borrows a `LineRecord` during that call only. Copy the
record to keep its `start`, payload `data` and `ending` together.
The payload excludes the terminator. An open reader's
`consumed()` includes a pending CR. Closed state precedes offset
overflow and both errors leave the reader and consumer unchanged.

Between calls the buffer holds exactly the bytes after the last
delivered terminator, except for at most one trailing CR. Delay
that CR across empty chunks. Pair it with an immediately following
LF or deliver it alone before processing the next byte. LF without
a pending CR ends a record immediately. Thus CRLF is indivisible
and concatenating payloads and terminators recovers the input.
Finish resolves a dangling CR, always emits one `eof` record
(empty on empty input or after a terminator) and closes until
`reset()` discards state and reopens at zero.

For b bytes over c feeds use O(1+b+c) total time plus callback
work. One growth can copy the pending line. Capacity for the
longest line is retained until reset or destruction. A stream
without breaks may require the entire stream in memory. Reader
copies own independent pending bytes. Saving a record takes
linear payload work and storage. Other operations cost O(1)
excluding callbacks.

Check a complete-input lookahead model at every split of 3,280
words through length seven over {a,CR,LF} and binary data.
Also split multibyte text bytewise against pinned `splitlines`.
Its other Unicode separators and omission of a trailing empty
line differ from this contract. Test pending copies, source
mutation, reset, offset rollback and closed calls. On Intel
[Boost.Regex](references.md#c80--line-boundaries) agreed on
all 86,926 records from 21,845 binary inputs, including the
EOF convention. This complete-input comparison is pending
on AMD. It does not check incremental state.

At 65,539 bytes the table includes the work of the synchronous
consumer. On AMD whole feeds beat 31-byte chunks in 14/15 groups
(losing on 17 unbroken bytes) and beat single bytes in 15/15.
On Intel whole feeds beat chunks in 7/15 groups and single bytes
in 14/15. Each full suite passed 659 cases and the three additional
runners.

| Fixture at n=65,539 | AMD whole | AMD 31 bytes | Intel whole | Intel 31 bytes |
|---|---:|---:|---:|---:|
| Unbroken | 4.99e+04 (10) | 6.49e+04 (5.5) | 3.63e+04 (4.5e+02) | 5.81e+04 (1e+03) |
| Mixed | 5.07e+04 (35) | 9.19e+04 (1.4e+02) | 8.43e+04 (1.2e+03) | 9.25e+04 (1.4e+03) |
| Empty lines | 4.86e+04 (15) | 6.97e+04 (34) | 7.13e+04 (6.9e+02) | 4.56e+04 (1.1e+02) |

## F189–F192 · Unicode recovery

All four conversions take a complete input span, initialized output
span, optional start index and optional policy. Width 1 is the default.
Widths 2, 4, 8 and 16 use complete ASCII blocks and handle all other
characters one at a time. Each call returns `TranscodeResult` with
the absolute next source index, number of units written in this call
and completion status. No terminator is added. A zero is data.

| Conversion | Source unit | Output unit | Room for one scalar | Example |
|---|---|---|---:|---|
| `utf8_to_utf32` | UInt8 | UInt32 | 1 | [Decode](../examples/utf8_to_utf32.mojo) |
| `utf32_to_utf8` | UInt32 | UInt8 | 4 | [Encode](../examples/utf32_to_utf8.mojo) |
| `utf16_to_utf8` | UInt16 | UInt8 | 4 | [Read a surrogate pair](../examples/recover_utf16.mojo) |
| `utf8_to_utf16` | UInt8 | UInt16 | 2 | [Recover a byte sequence](../examples/recover_utf8.mojo) |

On `output_full`, reuse the same input with `start=result.next`
and a fresh output span. The next scalar has consumed no input.
The table gives the capacity that guarantees progress. On
`invalid_input`, select a recovery policy or fix the input first.
The default `UnicodePolicy.strict` stops at the malformed sequence.

Both recovery policies emit U+FFFD. Choose `UnicodePolicy.replace`
for maximal subparts. Choose `UnicodePolicy.nowide` to match
Boost.Nowide's consumption. For example, hexadecimal E2 41 42
becomes **�AB** with `replace` and **�B** with `nowide`. The latter
consumes the attempted continuation even when it is an ASCII byte.
Use strict decoding if a skipped delimiter would change meaning.

[Exact recovery rules and measurements](f-series/review-wave48.md)
