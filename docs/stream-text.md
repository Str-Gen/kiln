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
Boost.Locale comparison agreed on 196,894 AMD rows. It covers
validity, count on success and valid prefix on failure. Native
tests establish the precise offending byte and stream lifecycle.

At n=65539 the whole-buffer path lost to Boost for all three
shapes, as it did at the four smaller sizes. Whole native calls
beat each chunked variant in all 15 groups and the pinned path in
5/15. Prefer the pinned implementation for large contiguous
inputs on this AMD host. Intel remains pending on the CPU lock.

| Fixture | AMD native | AMD Boost |
|---|---:|---:|
| ASCII | 4.85e+04 (5) | 2.42e+04 (10) |
| Mixed | 1.05e+05 (9.3e+02) | 6.54e+04 (60) |
| Malformed | 1.04e+05 (1e+02) | 6.58e+04 (5.2e+02) |
