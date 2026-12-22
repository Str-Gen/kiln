# Streaming algorithms

Run `pixi run test-streaming` or `pixi run example-streaming`.
See [source](../src/datastructures/streaming.mojo), [tests](../tests/test_streaming.mojo),
[example](../examples/streaming.mojo) and [driver](../benchmarks/streaming.mojo).
Use the [verification protocol](horizon.md#verification-method). Report median
ns per call (MAD), seven repetitions after two warmup batches, CPU 3.
All spans may be empty and require only scalar alignment. Input spans
are borrowed and remain valid. Equal-length rules are checked before
any callback, scan or write. All payload counts omit descriptors,
allocator rounding and caller-owned data.

## C57 · Segmented inclusive scan

`segmented_inclusive_scan[M, width](values, flags, initial)` takes
equal-length spans and an optional seed, defaulting to the monoid
identity. A nonzero UInt8 starts a new segment **at** that element.
The first value starts one regardless of its flag. Own one result
per input, none on empty. Mismatch raises `StreamError.length_mismatch()`.
Supply a pure associative monoid with independent copy semantics
and representable seeded prefixes. Only `IntSum` uses vector widths
above one. Width defaults to one and must be a positive power of two.

The scalar accumulator is the left fold from the most recent start
through the previous value. Reset before combining, then copy the
new fold to output. This preserves order for strings and other
noncommutative operations. The pinned stdlib supplies List, Span,
sort and SIMD shifts, with no corresponding segmented scan in the
algorithm or iterator modules. Compare ordinary scans to Kiln's
`inclusive_scan` when no flags are set and maxima to sorted copies
of each segment prefix.

For each full vector block, a lane summarizes a suffix ending there.
Initially it holds one value and one flag. After each doubling step,
the flag is the bitwise OR across the doubled window, clipped at the
block start. The value sums from the last reset in the window, or
the whole window if absent. This follows by adding the preceding
window only when the nearer one has no reset. Once the window spans
the block, add the seed if a reset is present, otherwise the incoming
carry. Broadcast the final lane as the next carry. Blocks with zero
flags use plain prefix addition. All-reset blocks need only the seed.
Unsigned intermediate arithmetic preserves the low Int bits even
when a partial sum overflows before adding the seed. The contract
ensures the low bits decode the desired result. Full blocks and a
scalar tail initialize each owned output slot once.

At fixed width and constant-cost values time is O(n+1), output
O(n) and scratch O(1). The integer variant owns 8n payload bytes,
uses O(w) scratch lanes and takes O(log w) vector steps per mixed
block of w elements. A string result can require quadratic total
bytes. Pinned tests use an independent backward search and fresh
fold per prefix on all 8,191 flag masks through length 12. They
cover widths 1, 2, 4, 8 and 16, offsets and tails through length
127, distinct flag bits, extreme signed operands, empty input,
length mismatch and independent owned strings.

[Compare each segment](references.md#c57--segmented-prefixes)
and time result allocation, scan and release. Each driver validates
all outputs on both offsets against an independent streaming fold,
including the largest case. The four schedules have no resets, all
resets, periodic resets and irregular resets. The external adapter
must identify segment boundaries.

AMD matched all 657,801 trace lines. Scalar had the lower median
in 17 of 28 paired groups. For widths 2, 4, 8 and 16 the vector
path beat scalar in 9, 15, 20 and 21 groups respectively. Width 16
took 191,000 (1,400) on the largest irregular fixture, while width
2 took 1,120,000. For a single unflagged element width 16 took
18.3 (0.047). The scalar path remains the default.

| Fixture | AMD scalar | AMD Boost |
|---|---:|---:|
| No resets, 1 | 16.9 (0.025) | 7.87 (0.0073) |
| No resets, 1,048,579 | 4.08e+05 (4.7e+02) | 5.26e+05 (3.3e+02) |
| All, 1,048,579 | 3.91e+05 (1.7e+02) | 9.1e+05 (1.8e+03) |
| Irregular, 1,048,579 | 3.9e+05 (2.2e+02) | 1.33e+06 (4.8e+02) |
