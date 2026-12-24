# F053–F056 · Range composition

See the [API guide](../range-composition.md) for the prefix and
neighbor invariants, ownership and work bounds. Use the
[range composition panels](../references.md#range-composition-panels)
for generator details, exact revisions and comparison formats.

## Exact results

All matched Boost and Kiln outputs agreed with independent
models. For F053 compute the integer fold a value at a time,
saving the old accumulator for exclusive mode. For F054 start
from reversed input slices and label by position. Independently
check in-place XOR by editing indices n−1−2j in a copy. For
F055 compare each value to its immediate predecessor. For F056
keep the beginning of each unequal run. Check the first-three
cases by taking a prefix of each complete reference output.

| Driver | Matched Boost rows | Native rows | Native output elements |
|---|---:|---:|---:|
| [F053](../../benchmarks/transform_scan.mojo) | 21,650 | 108,250 | 26,142,550 |
| [F054](../../benchmarks/indexed_view.mojo) | 21,650 | 108,250 | 21,504,850 |
| [F055](../../benchmarks/adjacent_filtered.mojo) | 17,320 | 103,920 | 4,707,624 |
| [F056](../../benchmarks/uniqued.mojo) | 17,320 | 103,920 | 9,305,976 |

### First value in Boost.Range

The two adjacent filters in this Boost revision both return the
first item when present. The
[iterator constructor](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/adjacent_filtered.hpp#L62-L67)
starts at the input begin. The
[default_pass switch](https://github.com/boostorg/range/blob/7481e429b023655a6e77799d5f2cf4788145d494/include/boost/range/adaptor/adjacent_filtered.hpp#L76-L102)
affects the increment loop. Both loops advance the predecessor
after a failed test. On `[7]` the `adjacent_filtered_excl` range
returns `[7]`. Kiln's explicit `include_first=False` yields `[]`.
Mode 1 therefore had 4,300 raw differences, one per nonempty
case. The independent model matched all raw results with the
first item included. The matched adapter skips it once.

### Boundaries

An early width-one vector shuffle failed the pinned compiler's
IR verifier. The width-one path now invokes the scalar lane
operation directly. A noncommutative rightmost-value monoid
checks the order of shifted groups. Other native tests cover
extreme labels including the final representable index, negative
steps in zip and transforms, move-only mutable entries, retained
signs and NaN bits, partial consumption and repeated exhaustion.
The [filter suite](../../tests/test_filtered.mojo) checks every
16-lane byte mask with distinct payloads, signed and unsigned.

## Timing procedure

Use the Intel Core Ultra 7 255H with AVX2, powersave, fixed to P
core 3. Use pinned Mojo 1.3.0 (421b1046), G++ 16.2.1, the
[array protocol](../references.md#array-and-matrix-panels) and
`mojo build -O3 --fp-mode contract=off -I build` after packaging.
Build each C++ adapter with C++17, `-O3 -march=x86-64-v3
-ffp-contract=off -DNDEBUG`. Check the dependency file against
the pinned include roots.

Use n = 7, 257, 4,099 and 65,521, offset 1 and seed 617. Timed
mode is 100 times the operation plus the input group. Operations
use the comparison numbering.

| Driver | Modes |
|---|---|
| F053 | 0, 1, 4, 7, 9, 101, 104, 108, 200, 202, 204, 305, 308, 401, 404, 407 |
| F054 | 1, 4, 7, 101, 104, 107, 201, 204, 207, 301, 304, 307 |
| F055 | 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 100, 101, 104, 200, 203, 204, 208, 301, 304, 307 |
| F056 | 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 100, 103, 104, 107, 200, 203, 204, 208, 301, 304, 307 |

Generate input outside the timer. Measure view or iterator creation,
the query, result consumption and destruction. Make the input opaque
and the result observable. F053 includes returning the new list.
C++ value-initializes its vector. Kiln initializes each output as
it goes. F054 includes materialization, excluding the in-place test.
For F055 and F056 time a three-item prefix in operation 2 and a
complete pull loop in F056 operation 1. All other cases collect
the results into a new list. C++ reserves for the logical input
length. Kiln waits for the first match. F055 mode 1 includes the
C++ skip of the first item.

Use the [consumer](../../benchmarks/composition_consumer.mojo) and
[timer](../../benchmarks/value_timing.mojo). For a list use length
plus one and, when nonempty, add first, middle and last elements
with weights 1, 257 and 65,537. For pull loops start at 3 and
update by `s = 257*s + x + 1`. Each sample sums max(2,⌊16384/n⌋)
calls modulo 2⁶⁴. Require exact agreement with the model.
Take two warmups and seven samples, rotating the first width.
Run an extra native process to warm the host. Repeat three
times, with Boost first in round two and Mojo first in the
other two rounds. Report the median of process medians in ns
per complete query.

### Paired trials

Rotate the first version within each width. Compare medians in
each of three processes. Encode version v in the width field
as 100v+w.

- F053 uses widths 1, 4, 8 and 16. The baseline separately combines
  the incoming carry with the local prefixes and with the local
  total. Variant 1 computes inclusive values once, broadcasts the
  last lane and uses the prior carry to fill the exclusive shift.
  Variant 2 unrolls four blocks at a time in the baseline. Variant
  3 combines both changes.
- F055 and F056 use widths 1, 16, 32 and 64. The baseline caches
  each matching vector for pulls and uses one speculative store
  per lane to compact mixed groups in the bulk drain. Variant 1
  replaces those stores for bytes with two masked half-group
  lookups and a 16-byte shuffle. Variant 2 also retains just the
  mask and reads each pending hit from the original borrowed
  source. Variant 3 additionally omits the skip for empty groups
  in wide byte drains.

## Intel results

All 38,220 timing checksums and all 76,608 paired trial checksums
matched. The table shows selected medians. A, B and C stand for
widths 4, 8 and 16 for F053–F054 and 16, 32 and 64 for F055–F056.
The B range spans the three process medians. The trial column
gives the range of baseline time divided by variant time at B.
It uses variant 1 for F053 and variant 2 for F055 and F056.
A ratio above one favors the variant.

| ID | Mode | n | Width 1 | A | B | C | Boost | B range | Trial |
|---|---:|---:|---:|---:|---:|---:|---:|---|---|
| F053 | 4 | 257 | 71.5 | 74.2 | 58.2 | 60.7 | 67.4 | 55.7–58.6 | 0.936–0.984 |
| F053 | 4 | 65,521 | 13,346 | 13,143.5 | 10,863.5 | 12,135 | 18,704.5 | 10,773.5–10,876.5 | 0.892–0.905 |
| F053 | 104 | 65,521 | 13,356 | 12,348 | 12,316 | 12,800.5 | 18,758 | 12,244.5–12,338 | 0.973–1.033 |
| F053 | 204 | 65,521 | 25,928.5 | 30,721.5 | 23,961.5 | 25,315 | 32,964.5 | 23,907.5–23,968 | 1.250–1.254 |
| F053 | 305 | 65,521 | 23,532.5 | 20,921.5 | 23,359.5 | 28,617.5 | 20,114 | 23,351–23,450.5 | 1.175–1.178 |
| F053 | 404 | 65,521 | 9,175 | 7,525.5 | 5,882 | 7,295.5 | 9,099.5 | 5,818.5–5,882.5 | 0.974–0.983 |
| F054 | 4 | 257 | 73.5 | 55.4 | 35.6 | 29.3 | 104.3 | 35.4–37.9 | — |
| F054 | 4 | 65,521 | 12,965.5 | 11,322 | 6,608 | 4,683 | 27,885.5 | 6,605.5–6,611 | — |
| F054 | 104 | 65,521 | 13,364 | 3,231.5 | 1,599.5 | 1,358 | 27,930 | 1,578–1,600.5 | — |
| F054 | 204 | 65,521 | 6,624 | 3,079 | 1,539 | 1,097 | 14,108 | 1,536–1,540 | — |
| F054 | 304 | 65,521 | 2,666 | 3,473.5 | 3,335 | 2,844.5 | 5,772.5 | 3,332–3,345.5 | — |
| F055 | 204 | 257 | 4.5 | 3.6 | 3.5 | 4.2 | 2.6 | 3.4–3.6 | 0.916–0.996 |
| F055 | 0 | 65,521 | 17,403.5 | 3,696.5 | 1,977.5 | 1,330.5 | 9,912.5 | 1,963–1,996.5 | 0.973–0.983 |
| F055 | 1 | 65,521 | 23,318 | 7,686 | 5,164.5 | 3,122 | 47,570.5 | 5,138–5,186 | 4.063–4.335 |
| F055 | 4 | 65,521 | 140,176 | 8,272.5 | 5,541.5 | 4,263 | 164,237.5 | 5,434–5,702 | 4.362–5.139 |
| F055 | 8 | 65,521 | 21,313 | 4,538 | 2,946 | 2,804 | 14,927.5 | 2,914.5–2,964.5 | 2.642–2.712 |
| F055 | 104 | 65,521 | 156,492.5 | 4,113 | 3,889.5 | 3,281.5 | 164,591 | 3,857.5–3,916 | 5.594–6.724 |
| F055 | 204 | 65,521 | 13.5 | 9 | 9 | 10.5 | 12.5 | 9–9.5 | 0.825–1.000 |
| F055 | 304 | 65,521 | 62,919 | 5,184 | 3,694.5 | 3,099.5 | 74,059 | 3,541–3,705 | 4.172–4.394 |
| F056 | 204 | 257 | 3.2 | 3.7 | 3.7 | 4.6 | 2.3 | 3.3–4.5 | 0.979–0.990 |
| F056 | 0 | 65,521 | 17,244 | 3,704.5 | 1,957.5 | 1,309.5 | 10,010 | 1,912–1,979 | 0.967–1.002 |
| F056 | 3 | 65,521 | 21,526.5 | 5,352.5 | 2,817 | 2,974.5 | 38,657.5 | 2,809–2,865.5 | 6.888–7.351 |
| F056 | 4 | 65,521 | 23,009.5 | 7,361 | 4,497 | 3,853 | 40,520 | 4,485.5–4,603 | 4.391–4.633 |
| F056 | 104 | 65,521 | 66,382.5 | 72,916.5 | 68,468 | 70,762 | 40,919 | 68,454.5–68,477.5 | 2.734–2.743 |
| F056 | 107 | 65,521 | 31,890 | 2,365.5 | 1,749.5 | 1,849 | 19,070 | 1,722–1,751.5 | 1.717–1.735 |
| F056 | 204 | 65,521 | 9 | 8.5 | 8.5 | 10 | 8.5 | 8.5–9 | 1.049–1.053 |
| F056 | 304 | 65,521 | 11,602 | 4,643 | 3,145.5 | 2,461 | 14,057.5 | 3,115.5–3,206.5 | 4.111–4.418 |

At width 8 the single combine helped the exclusive maximum
and the rightmost-nonzero scan. The inclusive sum on group 4
got slower. Keep a separate carry addition for IntSum and reuse
the full combine for the other monoids. Four-block unrolling
plus the single combine did improve that inclusive sum at widths
8 and 16, but cost time at width 4. Keep one block per iteration.

Byte compaction helps when a group has both kept and dropped
lanes. On group 4 at width 32, variant 2 improved full adjacent
selection by at least 4.36× over the baseline in the paired run.
Keeping the mask alone also helped the complete F056 pull loop.
That pull loop on group 4 still took longer than width one.
Empty groups benefit from the existing skip. The three-item
prefix is often too short to amortize vector setup. The reversed
step-five copy in F054 likewise favored scalar execution here.
These choices and measurements apply to the Intel run.

The four benchmark executable text sizes in order were 50,288,
43,324, 81,094 and 76,530 bytes. Keep raw records in
`profiling/F053/intel` through `profiling/F056/intel`.
Use `final-{mojo,boost}-{1,2,3}.csv` for separate processes
and `trial-final-{1,2,3}.csv` for paired measurements.

## Verification

The 14 focused Intel runners passed 89 cases. Thirteen examples
produced identical output from source and package. All 23 invalid
programs were rejected as expected. The existing scan benchmark
also ran against the shared prefix kernel. Thirteen generic x86-64
runners passed 81 cases. Cross compilation covered generic AArch64,
Cortex-A78 and Zen 5. Execution on blue0 remains pending.

The clean Intel suite left all 1,213 Mojo files unchanged under
formatting and built a 4,622,314-byte package. All 352 test tasks
passed, with 1,770 cases in 349 runner summaries and three
standalone assertion programs. No tests were skipped. All 350
examples ran. The existing unused loop variable warning in the
linked deque test remains. The source manifest matched before
and after verification.
