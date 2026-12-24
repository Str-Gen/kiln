# F045–F048 · Sequence queries

The [API guide](../sequence-queries.md) distinguishes early exit on
a mutable iterator from grouped classification on a borrowed span.
Use the [reference panels](../references.md#early-exit-panels) for
the pinned Boost files, generation rules and output order.

## Exact results

All integer, Boolean and input fingerprint comparisons passed. Each
of 145 lengths and ten patterns was checked at three starting offsets.
An independent model checked every field on both sides. The native
panel runs the generic callback path as well as seven widths.

| Component | Boost rows | Native rows | Result fields compared |
|---|---:|---:|---:|
| F045 quantifiers | 4,350 | 34,800 | 139,200 |
| F046 reverse searches | 4,350 | 34,800 | 139,200 |
| F047 partition queries | 4,350 | 34,800 | 69,600 |
| F048 sorted prefixes | 4,350 | 34,800 | 139,200 |

The scalar callback tests verify encounter order, the precise
iterator state after early return and the first call reporting
`StopIteration`. The prefix tests include every binary pattern
through length 11 for validation and every ternary pattern through
length eight for ordering. Other cases include offset loads, bit 63,
comparator equivalence on move-only records and floating-point
unordered pairs. We use `all`, `any`, sorting and direct comparisons
from the pinned stdlib where their contracts overlap.

The [common SIMD search](../../src/datastructures/_lane_search.mojo)
also handles first-outside queries in F043 and the prevalidation in
F041. Replaying all three F041–F043 native streams reproduced the
earlier bytes, including the [F042 endpoint results](review-wave11.md#endpoint-discrepancies).
The existing [numeric conversion tests](../../tests/test_numeric_cast.mojo)
cover batch failure positions independently of the lane stream.

## Intel protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, pinned to P core
3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the [array flags and
dependency checks](../references.md#array-and-matrix-panels).
Run one process at a time. Generate the
[sequences](../../benchmarks/sequence_inputs.mojo) outside the
[timer](../../benchmarks/value_timing.mojo). Use state 641 and
lengths 7, 257, 4,099 and 65,539. Start one element into the
array. Reserve n+2 input slots. Each slot takes one byte for
F045–F047 and four bytes for F048. Querying requires no output
allocation. Keep the input opaque to the compiler, add one to each
Boolean or position and consume the sum. Require the exact sum
over max(2,⌊16384/n⌋) calls per sample.

In the drivers the tens digit selects the operation and the units
digit selects an input pattern from the reference protocol. The
following entries list the patterns by operation in order, starting at
operation zero.

| Driver | Timed operations and patterns |
|---|---|
| [F045](../../benchmarks/quantifiers.mojo) | All 1,0,7 · any 0,2,3 · none 0,6 · one 0,2,4,1,9,6 |
| [F046](../../benchmarks/reverse_search.mojo) | Last zero 1,0,8 · nonzero 0,2,3 · marked 0,3,7,9 · unmarked 1,5 |
| [F047](../../benchmarks/partition_queries.mojo) | Lookup 0,1,3,7 · validation 0,1,5,2,6,7,8 |
| [F048](../../benchmarks/sorted_until.mojo) | Ascending 0,1,2,3,4,6 · descending 5,7 · strict ascending 0,4 · strict descending 5,8 |

One untimed native process warms the host. Run three rounds, native
first in rounds one and three and Boost first in round two. Discard
two warmup samples and retain seven. Rotate the first native width.
Use 1, 8, 16, 32, 64 for bytes and 1, 2, 4, 8, 16 for 32-bit keys.
Record the median of three process medians in ns per complete query.
The shortest queries include barrier and timing overhead, so ratios
for single comparisons are sensitive to noise.

## Paired experiments

The baseline tested one full group at a time then walked the
remainder scalarly. Exactly-one counted set bits up to the second
hit. Partition validation remembered whether the prefix included
a miss and cleared the initial run of ones in the current mask.
Lookup stopped bisection with at most one group left.

The shared scan specializes direction and whether the caller needs
a position. After checking the first group it tests the union of
four consecutive masks. The final group can overlap earlier misses.
Exactly-one locates the first match and searches its suffix for
another. Partition validation locates the first failure and searches
its suffix for a match. For lookup we test the two endpoints before
bisecting when a vector fits. The other candidate uses the same
shared search without unrolling and halves a fixed unresolved size
without endpoint tests for lookup.

For F043 use the 32-bit keys from F048 modes 0, 1, 2, 3 and 7 with
bounds [0,200000]. The baseline is the previous F043 search, which
already unrolled up to the target width. Compare all three versions
in one driver per component. Use the same lengths, repetitions, warmups
and samples. Rotate version order as well as starting width. Encode
version v as 100v+w in `trial-final-*.csv` with v = 0 for baseline,
1 for the four-group version and 2 for the non-unrolled candidate.
Compare process medians within each of three processes.

## Intel observations

All 24,696 consumed scores matched. The paired runs matched another
68,040 scores including the F043 regression panel. These are selected
complete queries from the protocol above. Scalar means the native
width-one specialization. W is 32 for byte inputs and eight for
32-bit keys. The range gives the lowest through highest W process
median in ns. The last two columns give the range of paired baseline
time divided by the four-group time or the non-unrolled time at W.
Ratios above one favor the candidate.

| Driver | Mode | n | Scalar ns | W ns | Boost ns | W range | Four groups | One group |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| F045 | 1 | 7 | 4.94 | 4.97 | 3.14 | 4.93–6.31 | 1.17–1.21 | 1.17–1.20 |
| F045 | 1 | 257 | 215.11 | 8.86 | 28.02 | 8.75–9.05 | 0.96–1.03 | 0.72–0.75 |
| F045 | 1 | 4,099 | 2610.67 | 68.67 | 135.33 | 67.67–88.67 | 1.51–1.68 | 0.50–0.53 |
| F045 | 1 | 65,539 | 41760 | 1293 | 1331 | 1288.5–1650.5 | 1.12–1.13 | 0.47–0.47 |
| F045 | 0 | 65,539 | 22 | 21.5 | 13 | 17.5–29.5 | 0.74–0.84 | 0.80–1.00 |
| F045 | 34 | 65,539 | 34764 | 1306.5 | 1302 | 1302.5–1660.5 | 1.37–1.40 | 0.57–0.59 |
| F046 | 23 | 257 | 158.92 | 7.65 | 98.38 | 7.59–7.68 | 0.90–0.93 | 0.62–0.64 |
| F046 | 23 | 65,539 | 36816 | 1255.5 | 26740.5 | 1254.5–1257.5 | 1.17–1.18 | 0.48–0.49 |
| F046 | 0 | 65,539 | 19.5 | 25.5 | 13 | 17.5–36 | 1.60–1.67 | 1.00–1.62 |
| F047 | 7 | 65,539 | 32.5 | 20 | 11.5 | 20–20.5 | 1.17–1.40 | 0.84–0.93 |
| F047 | 17 | 65,539 | 12999.5 | 600.5 | 785.5 | 599–604.5 | 2.52–2.54 | 1.07–1.08 |
| F047 | 16 | 65,539 | 9.5 | 14.5 | 7 | 14–14.5 | 0.50–0.83 | 0.52–0.92 |
| F048 | 0 | 65,539 | 12975.5 | 3704 | 12783 | 3660–3704.5 | 1.25–1.26 | 0.84–0.85 |
| F048 | 1 | 65,539 | 8.5 | 11 | 6.5 | 10–11 | 0.73–1.44 | 0.70–1.44 |
| F048 | 24 | 65,539 | 12646 | 3646 | 12790.5 | 3635–3646.5 | 1.25–1.26 | 0.78–0.78 |

Keep the four-group search for long scans. It also lets validation
skip a long homogeneous run using the same operation as the first
search. The two searches cost more for an early violation in random
input (F047 mode 16). The lookup itself does little work and Boost
was faster on the interior boundary above. At n = 257 the new reverse
search cost more than the baseline in mode 23. F043 at n = 65,539
and width eight gave a paired ratio of 1.00 to two decimals for
modes 0, 2 and 3. The other candidate gave 0.41–0.46 on those modes.
These data support sharing the implementation. Use scalar callbacks
when exact short-circuit evaluation matters. Small differences
between separate processes are inconclusive given the variation.

GNU `size` reported text sizes of 45,709, 43,537, 36,489 and
44,852 bytes for the four native drivers in ID order, including their
input generation, timing code and five widths.

## Verification

Thirteen Intel runners passed all 68 cases. All 13 examples had
identical output from source and the compiled package. Sixteen
unsupported widths and predicate type combinations were rejected.
Generic x86-64 execution passed 44 cases across nine runners.
Cross builds produced generic AArch64, Cortex-A78 and Zen 5 objects.
Execution on blue0 remains pending.

The clean Intel run left all 1,176 files unchanged under formatting.
The compiled package occupied 4,535,222 bytes. All 344 test tasks
passed, with 1,727 cases in 341 runner summaries, no skipped cases
and three standalone assertion programs. All 342 examples ran.
The existing unused loop variable warning in the linked deque test
remains. The source manifest matched before and after the run.
