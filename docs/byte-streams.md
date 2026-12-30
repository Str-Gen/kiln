# Byte streams and newline filters

Use [line filters](line-filters.md) for whole LF-delimited records,
selection and rewriting across input and output boundaries.

Operate on memory supplied by the caller. All counts and positions
are byte counts. These devices do no decoding, file access or
allocation. Keep the underlying storage alive and fixed in size.
Reuse an instance across short reads, chunk boundaries and output
replacement.

| Task | Example | Focused test |
|---|---|---|
| F097 | [Read, seek and write](../examples/byte_windows.mojo) | `pixi run --locked test-byte-windows` |
| F098 | [Change line endings](../examples/newline_filter.mojo) | `pixi run --locked test-newline-filter` |
| F099 | [Count bytes and breaks](../examples/stream_counter.mojo) | `pixi run --locked test-stream-counter` |
| F100 | [Copy to two sinks](../examples/stream_copy.mojo) | `pixi run --locked test-stream-copy` |

## Windows and positions

`ByteSource(immutable_span)` borrows initialized bytes. Copying it
copies the cursor independently. `ByteSink(mutable_span)` borrows a
fixed writable window and is movable. `position()` is the next
zero-based index. `remaining()` counts bytes to the end. Use
`seek(offset, origin)` relative to `SeekOrigin.start` (default),
`current` or `end`. The closed interval from zero to the length is
valid. Test the offset against both remaining distances before
adding it. `ByteStreamError.invalid_seek()` preserves the cursor.

`source.read(dst)` and `sink.write(data)` copy the shorter of the
request and the remaining window. Return and advance by exactly
the copied length. Zero means no transfer. Each individual transfer
uses move semantics for overlapping byte ranges. For multi-device
transfers and filtering use disjoint windows throughout.

## Normalization with short output

Create `NewlineFilter(target)` with `LineEnding.lf`, `cr` or
`crlf`. Using `eof` raises `invalid_ending()`. A call to
`feed[w](data, output)` returns `StreamProgress(read, written)`.
Keep the unread suffix. Only the indicated prefix of the output
has been written. Input and output may have different lengths.

A trailing input CR remains pending until the next nonempty input
or end. A following LF completes the same break. Any other next
byte begins a separate record. An output CRLF can span two calls.
The pending LF is emitted before more input is read. An empty
destination consumes nothing, and a call can consume a CR without
writing anything. Check both progress fields.

At end, call `finish(output)` and consume the returned number of
bytes. Retry with another window until `closed()`. The first call
ends input even with zero capacity. Subsequent `feed` calls raise
`closed()`, as does `finish` after the last pending byte. Copies
of the filter preserve both pending states and finalization status.

## Counting and detection

`StreamCounter(characters=0, lines=0)` accepts nonnegative starting
totals. `feed[w](data)` records bytes and raw LF bytes as
`characters` and `lines`, matching a byte counter in Boost.Iostreams.
An unterminated record adds no raw line. `snapshot()` returns
`StreamCounts`. Its `lf`, `cr` and `crlf` fields separately count
resolved terminators since construction. `mixed()` reports at
least two conventions. `final_newline` reflects whether the most
recent byte was LF or CR. Empty chunks leave it unchanged.

A pending CR counts as a byte immediately. `finish()` resolves a
last lone CR, closes the counter and returns final counts. Later
calls to `feed` or `finish` raise `closed()`. Invalid starting totals
raise `negative_count()`. A failed `overflow()` check leaves the
entire state, including any pending CR, unchanged. For owned records
and absolute byte positions use [LineReader](stream-text.md).

## Copy and resume

Use `copy_bytes(source, sink)`, `tee_bytes(source, first, second)`
or `copy_filtered[w](source, sink, filter)`. Each accepts a positive
`block` size, default 4,096, and rejects `invalid_block()` before
touching data. The block bounds the input offered at each step.
The filtered copy also finishes the filter when input runs out.

Success returns `StreamProgress`. If a sink fills before completion,
`ByteStreamError.no_progress(read, written)` reports the committed
prefix for this call. For a tee, both sinks receive exactly the same
prefix and `written` counts bytes per sink. Replace the full
destination and retry with the same source and, when filtering,
the same filter. An exhausted source may still have filtered output
to drain. No transfer loops on zero progress.

## Work and lane widths

Each transfer takes O(1+read+written) time. Counts take linear time
in chunk size. Other operations take constant time. All use O(1)
scratch at fixed width. The filter and counter accept widths 1, 8,
16, 32 and 64. Normalization defaults to 16. Counting defaults to
the native byte width up to 64 and can use narrower groups in the
tail. Width one keeps a scalar path. See [Wave 25](f-series/review-wave25.md)
for checks and measurements.
