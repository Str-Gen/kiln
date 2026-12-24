# F041–F044 · Checked conversions and binary records

The [conversion contract](../numeric-conversion.md) specifies target
intervals and the distinction between replacement and rejection. The
[field layout](../endian.md#packed-simd-groups) explains why two
overlapping byte windows fit without padding. A [record cursor](../records.md)
uses the same validation before consuming a sequence.

## Results against Boost

Use the [conversion and wire panels](../references.md#conversion-and-wire-panels)
for exact revisions, build flags, input order and emitted columns. The
Intel replay compared each input and status in order. All native rows
agreed with independent models.

| Component | Rows | Comparison with default Boost |
|---|---:|---|
| F041 integer to integer | 262,144 | All eight source types by eight targets match, including overflow direction |
| F042 floating source | 270,336 | 52 range verdicts differ. Every conversion performed by both sides matches. |
| F043 inclusive clamp | 68,316 | 1,024 headers and 67,292 element rows match |
| F044 consecutive fields | 114,772 | All 28 width, signedness and order combinations match on 4,099 fields |

### Endpoint discrepancies

The pinned [Boost.NumericConversion checks](https://github.com/boostorg/numeric_conversion/blob/d1b479f7a4aa54d8ffb93d8dc4ee0c24670210d8/include/boost/numeric/conversion/detail/converter.hpp#L126-L173)
compare the input with endpoints computed in its own floating type.
The exact rational model decoded each source and compared its rounded
integer with the destination limits. It also checked the corresponding
ordinary integer-valued rounding operation.

| Rule | Input at issue | Source → destination | Count |
|---|---|---|---:|
| Truncate | Signed minimum | Float32 → Int32 or Int64, Float64 → Int64 | 12 |
| Ceiling | Signed minimum | Same pairs | 12 |
| Ceiling | One past the maximum | Float32 → signed and unsigned 32 or 64, Float64 → signed and unsigned 64 | 28 |

At the signed minimum L, `LE_PrevLoT` checks x ≤ L−1. For these
pairs the subtraction rounds back to L. The exact input L fits, so
Kiln returns L. At the exclusive upper endpoint U, `GT_HiT` checks
x > float(U−1). When that endpoint rounds up to U the test accepts U.
Kiln rejects it with positive overflow. Multiple fixture centers can
round to the same input. Counts include those repeated cases.

Keep both verdicts. The C++ emitter records the policy result and skips
the actual conversion of every out-of-range rounded value. None of the
inputs in the rounding timings encounters either discrepancy.

## Intel protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, pinned to P core
3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the [array flags and
dependency checks](../references.md#array-and-matrix-panels).
Run one process at a time. Use [the input generator](../../benchmarks/conversion_inputs.mojo)
and [timer](../../benchmarks/value_timing.mojo). Construct inputs
outside the timer with n = 7, 257, 4,099 and 65,539. Start state 437
per array and advance by the recurrence in the panel protocol.

Discard one native process as warmup. Run three rounds, native first
in rounds one and three, Boost first in round two. Discard two samples
per configuration in each process and retain seven. Rotate the first
native width. Each sample averages max(2,⌊16384/n⌋) calls. Time the
complete batch including allocation and destruction of any return list.
Keep inputs and results live at compiler barriers. For a list of m
values, consume m + first + 3·middle + 11·last, taking the middle at
⌊m/2⌋. For an index or conversion error consume the position plus one.
Check the repeated sum modulo 2⁶⁴ against an independent reconstruction.

- [F041](../../benchmarks/numeric_cast.mojo) narrows Int32 to UInt16.
  Take bits 25…40 of every state, numbering the low bit zero. Mode 0
  is valid. In modes 1, 2 and 3 set the first, middle or last value to
  65,536. The C++ adapter creates n output elements and catches positive
  overflow. Kiln's scalar path also initializes n slots. Its wider
  versions defer the 2n-byte allocation until validation succeeds.
- [F042](../../benchmarks/integer_rounding.mojo) takes bits 32…47,
  subtracts 32,768 and divides by eight. Modes 0…3 convert Float64 to
  Int32 by truncation, floor, ceiling and nearest even. Modes 4 and 5
  convert Float32 to Int16 by truncation and nearest even. Allocate
  4n or 2n output bytes respectively.
- [F043](../../benchmarks/clamp_range.mojo) uses F041's valid data.
  Modes 0 and 1 return a clipped copy or copy then clip in place.
  Both include a new 4n-byte output. Boost uses a reserved vector
  for the direct copy. Mode 2 finds the first outside position. Use
  [8192,57343] for these modes. Use [0,65535] in modes 3 and 4 for
  the final-element error and all-valid searches. Boost searches
  sequentially with `is_clamped`. Neither search allocates.
- [F044](../../benchmarks/endian_batch.mojo) takes b high bits of a
  signed 64-bit state by arithmetic shift. Choose b = 24, 32, 40,
  48, 56, 64 in six groups of three modes each. Begin one byte into
  a big-endian buffer with leading guard 53. Within a group decode
  into owned signed values (4n or 8n bytes), validate and store into
  preallocated bytes, or reverse all fields twice. Keep the intermediate
  byte buffer live. Score the entire target including its guard. The
  C++ adapter checks every narrower field's range before any store
  and reverses with opposite-order load and store. The fixed buffer
  operations have no result allocation.

## Paired experiments

The original paths initialized output storage before validation,
built lane diagnostics for every group and searched one group at a
time. Compare variants within one executable, rotating the order
by sample. Use the same timer, lengths, warmups and checksums with
widths 1, 4, 8 and 16. The following ratios divide the original
process median by the variant median within each of three processes.
All trials include the first-error check unless explicitly labelled
unchecked. Keep the separate raw files under `profiling/F0NN/intel/`.

1. In `variants-final-*.csv` compare F041 to two passes, extending
   reserved storage by each validated group and `SIMD.try_cast` with
   a scalar diagnostic rescan. For F042 modes 0, 3, 4 and 5 compare
   an ordered range test on rounded groups and an unchecked conversion
   on these guaranteed-valid inputs. F043 modes 0, 2, 3 and 4 test
   the pinned numeric clamp on copies and a four-group mask union on
   searches. All 12,096 scores matched.
2. In `paired-final-*.csv` compare the shared integer range scan, a
   floating-point return-path variant and the clipping scan. All 8,064
   scores matched. Test the first group separately and union up to
   four complete groups when the width is between two and the native
   width. On the first nonzero union revisit groups in order.
   The F041 prototype used a scalar `cast_lanes` on the first invalid
   element. The shipped code checks that element directly against the
   lower limit. Both use the same search.
3. In F042 `cold-final-*.csv` test a separate error routine after the
   combined ordered check. All 2,688 scores matched. Only a failing
   group unpacks the error position. Custom policies still receive only
   finite inputs, and the scalar case keeps its direct lane result.

| n = 65,539 | Width | Variant | Original / variant |
|---|---:|---|---:|
| F041 valid | 8 | Extend reserved storage | 1.488–1.510 |
| F041 valid | 8 | Shared prevalidation | 1.218–1.258 |
| F041 first invalid | 8 | Shared prevalidation | 91.274–106.217 |
| F041 middle invalid | 8 | Shared prevalidation | 4.016–4.170 |
| F041 last invalid | 8 | Shared prevalidation | 2.668–2.709 |
| F042 truncate Float64 | 16 | Combined test with fallback result | 0.793–0.844 |
| F042 truncate Float64 | 16 | Separate error path | 1.508–1.545 |
| F042 truncate Float64 | 8 | Separate error path | 1.680–1.701 |
| F043 early match outside | 8 | Shared search | 0.667–0.920 |
| F043 last invalid | 8 | Shared search | 1.391–1.405 |
| F043 all valid | 8 | Shared search | 1.390–1.398 |

Prevalidation gave up some throughput on valid input in exchange for
no output allocation on any integer rejection at widths above one.
Early rejection timings can be only a few nanoseconds. Allocation,
timer resolution and clock changes matter at that scale. The shared
search can cost more on a short prefix. It helps when the scan runs
through most or all of these arrays. The final implementation keeps
one-group search at width one and above the target's native width.

## Measurements

All 16,632 timed checks passed. Selected median times for n = 65,539
are in nanoseconds per batch. For each configuration take the median
of the three seven-sample medians. Boost uses the scalar C++ adapter.
The reversal row times two passes.

| Operation | w = 1 | 2 | 4 | 8 | 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Narrow valid | 11,952.5 | 10,742.5 | 6,341.5 | 4,318.0 | 4,511.5 | 4,977.5 |
| First invalid | 1,227.0 | 11.5 | 11.5 | 11.0 | 13.0 | 1,571.5 |
| Middle invalid | 7,079.0 | 2,317.0 | 1,194.0 | 675.5 | 1,042.0 | 3,506.0 |
| Last invalid | 11,743.0 | 5,060.0 | 3,012.0 | 1,698.5 | 2,073.0 | 5,356.0 |
| Truncate Float64 | 55,200.5 | 24,517.0 | 14,556.0 | 13,476.0 | 14,355.0 | 245,649.0 |
| Floor Float64 | 55,310.5 | 25,201.5 | 14,850.0 | 13,949.0 | 14,829.0 | 46,612.5 |
| Nearest even Float64 | 55,933.0 | 25,793.5 | 18,309.5 | 15,874.0 | 15,329.0 | 486,894.0 |
| Nearest even Float32 | 52,493.0 | 22,764.0 | 11,828.0 | 7,867.5 | 6,922.0 | 476,382.0 |
| Clip copy | 14,268.0 | 6,667.5 | 3,947.0 | 3,795.5 | 4,208.0 | 61,427.5 |
| Copy then clip | 19,437.0 | 10,666.5 | 7,530.5 | 6,547.0 | 6,687.0 | 8,377.0 |
| First outside | 8.0 | 9.0 | 8.5 | 10.5 | 9.5 | 8.5 |
| All inside | 10,268.0 | 7,665.5 | 3,741.0 | 1,755.5 | 2,069.0 | 2,278.5 |
| Load 24 | 193,500.0 | 9,379.0 | 6,259.0 | 8,291.0 | 4,151.0 | 100,257.5 |
| Store 24 | 36,956.0 | 22,448.5 | 14,061.0 | 10,011.0 | 10,782.0 | 29,258.5 |
| Reverse 24 | 52,046.5 | 19,659.0 | 11,390.0 | 7,669.5 | 7,886.0 | 214,648.5 |
| Load 40 | 200,347.5 | 11,887.0 | 19,546.0 | 8,975.5 | 13,114.0 | 150,111.5 |
| Store 40 | 56,004.5 | 26,748.0 | 20,310.5 | 18,750.5 | 17,494.0 | 47,603.5 |
| Store 48 | 65,286.0 | 26,463.5 | 19,805.5 | 21,414.0 | 22,210.5 | 57,362.0 |
| Reverse 56 | 76,448.5 | 22,932.5 | 16,912.5 | 16,831.5 | 20,414.0 | 297,126.0 |
| Store 64 | 75,199.5 | 11,875.5 | 11,718.5 | 23,064.0 | 14,217.5 | 24,688.5 |

Across all 198 configurations at this length the median relative
range of process medians was 0.92% and the maximum was 68.42%.
This is the range divided by the median. Within processes the median
absolute deviation divided by the process median had a median of
0.43% and a maximum of 26.09%. Keep the paired measurements for
optimizations and avoid inferring a general ranking from a single
width or from cross-process times.

The preferred width varies. The shortest measured 24-bit load here
uses width 16, while storing 64-bit values at width 8 costs nearly
twice the width 4 time. Wider shuffles can span several registers.
The text sizes reported by GNU `size` are 36,556, 72,927, 44,800 and
144,573 bytes in ID order, including the driver and its selected
specializations. The library stores no runtime conversion tables.

## Verification

The 10 focused runners passed 49 cases and all 10 examples matched
between source and the compiled package. Fifteen unsupported widths
and type combinations failed to compile. Seven components passed
generic x86-64 execution on Intel. The generic AArch64, Cortex-A78
and Zen 5 objects are compilation checks. Execution on blue0 remains
pending.

The clean Intel run left all 1,157 files unchanged under formatting.
The compiled package occupied 4,502,607 bytes. All 340 test tasks
passed, with 1,711 cases in 337 runner summaries, no skipped cases
and three standalone assertion programs. All 338 examples ran.
The existing unused loop variable warning in the linked deque test
remains. The source manifest matched before and after the run.
