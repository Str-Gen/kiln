# F013–F016 · Sequence rearrangement

The [operations](../sequence-rearrangement.md) share two existing
algorithms with other callers. Partition and gather rank records and
apply the same validated cycle swaps. The merge-sort tree now builds
nodes with the public two-input merge. Run compaction and the byte
algorithms share one mask-to-position convention, including a portable
small-width path. SIMD is optional for numeric values. Generic mutation
still supports move-only elements.

## Correctness

The [Boost panels](../references.md#sequence-rearrangement-panels)
matched all 47,898 full rows byte for byte on Intel. The permutation
rows include the forward and reverse order. Partition rows include the
split. Merges use tagged payloads. Compaction compares the representative
of each run. Counts are checked by reconstruction and through a separate
position adapter.

| Operation | Rows | SHA-256 |
|---|---:|---|
| Permutation | 6,624 | `456c32dc5ba16ac77721a0a106474c2dd2b193804dcccabbcfd9578d575f8c4e` |
| Partition | 13,911 | `937a249eccfcfc14ef5622fbb123adf967d195d454c60f801e17a67e912e98ff` |
| Merge | 11,802 | `88b6a0d89ce146335074b604caaafb9005d067fc2454304edcba9cf22cdbd214` |
| Runs | 15,561 | `6148a473f98aae362e0e9f4b276c01cef5923d56cbe0bf7ab2cbbb50321b5ae2` |

The native checks cover 46,234 permutations through length eight,
every binary partition mask through length twelve, aliased spans,
descending custom orders, signed-zero ties across a block boundary,
NaNs in runs and exact representative reconstruction. Move counters
and per-record destruction checks exercise ownership. Shape and
validation failures leave mutable inputs unchanged. Thirteen expected
compile failures cover illegal widths, incompatible predicates and
the existing byte-view and lifetime checks.

The C++ timing adapter for runs originally used an indexed range of
mutable references. Copying an iterator proxy in this configuration
changed the first input element. Repeated timing checks on
`[0, 0, 0, 0, 1, 1, 1]` caught the difference. Discard those samples.
The measured adapter uses integer positions into a constant input.
Check input preservation, positions, representative values and
reconstruction on the complete panel before measuring.

## Measurement method

Run on an Intel Core Ultra 7 255H with AVX2, powersave governor and
`taskset -c 3` on a P core. Use Mojo 1.3.0 (421b1046), host defaults,
`-O3 --fp-mode contract=off -I build`. Compile each C++ driver with
G++ 16.2.1 using `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
and the Boost revisions above. Each implementation runs alone. Use a
preliminary warm native process and rotate executable order over three
processes per implementation, including the earlier partition variant.
Discard two samples per configuration in each process. Retain seven.
Report median ± median absolute deviation across 21 samples in ns per
operation, including destruction of temporary results. Check all
repetition counts and checksums against simple models before accepting
times. Keep CSVs under `profiling/F013/intel/` through `profiling/F016/intel/`.

Use n = 7, 33, 257, 4,099 and 65,539. Repeat max(2, floor(32768/n))
times. Use the same state generator as the correctness panels with
offset zero unless stated otherwise. Retain all outputs at a compiler
barrier. For a list of integers sum the first, middle (floor of length
divided by two) and last elements. Width zero in raw CSV names the
generic path. Widths 1, 2, 4, 8 and 16 exercise numeric paths.

- [Permutation](../../benchmarks/permutation.mojo) uses values 71i+3.
  Test identity, reverse, rotation and shuffle from the panel. Separate
  plan construction, checked mutation, reuse on a fresh copy and owned
  numeric gathering. Consume length and swap count at construction.
  Include copying the payload in both in-place measurements. Boost
  consumes a copied order and assumes validity, so only compare to
  the checked one-shot operation with the same unchanged input contract.
- [Partition](../../benchmarks/stable_partition.mojo) uses the five
  bit streams and the same even test as the panel. Include a fresh
  payload copy in every call and add the split to the checksum. The
  earlier numeric loop allocated n scratch values immediately and used
  two compressed stores for every full group.
- [Merge](../../benchmarks/merge_sorted.mojo) uses n keys on each side.
  Use disjoint ranges `i+ns`, alternating `2i+s`, tied
  `floor(i/(s+2))` and irregular cumulative sums of the top three
  random bits with offset s. For a fifth case take the irregular
  right side with max(1, floor(n/31)) keys and multiply those keys by
  31. Reserve the combined length. Add output length to the checksum.
- [Runs](../../benchmarks/adjacent_runs.mojo) uses constant eight,
  `floor(i/65)`, `floor(i/4)`, the top random bit and all distinct i.
  The input span begins at offset one. Store representative and count
  together with ordinary dynamic growth. Sum the number of runs, first
  and last representatives and middle count. Include the C++ count
  adapter in its time.

## Follow-up on short replacements

The [earlier measurements](review-wave03.md) showed a large setup cost
for one-shot growth on seven bytes. [One-shot replacement](../byte-search.md)
now scans candidate starts directly for a needle up to eight bytes.
Longer patterns retain the shift tables and bounded fallback. Count
and emission still use the same cursor rules. The added test covers
lengths one through nine with pattern and replacement both borrowed
from the input. All 163,992 rows from the four byte panels still match.

Repeat the [replacement driver](../../benchmarks/byte_replace.mojo)
and its Boost reference with the wave 3 inputs, repetition counts,
flags and warmup. Include the pre-change binary from wave 3. Rotate
three processes for each and compare all checksum columns. Keep the
separate `f04-*.csv` files in `profiling/F011/intel/`.

## Integration

The 23 new tests and 42 related regression cases passed on the Intel
host. All 23 sequence cases and 27 byte cases passed under a generic
x86-64 build. Ten examples produced identical output from source and
the separately built package. The package grew from 4,043,903 bytes
to 4,082,511 bytes. The new benchmark drivers reuse the existing
reporting code. Compiled plans keep one transposition per required
swap in addition to the source order. The numeric partition delays
allocation, and the run output grows with the number of groups.

Generic AArch64 Linux code generation succeeded for each new test,
example and driver, and Cortex-A78 code generation for the drivers.
The AArch64 merge object contains `zip1` and `zip2`. Zen 5 objects
built for all four new tests and drivers. The partition and gather
driver objects contain `vpcompressq` and `vpgatherqq` respectively.
This confirms instruction selection only. Native AMD and ARM runs
remain open.

## Intel observations

All 17,955 sequence records and 8,820 follow-up replacement records
passed checksum and work checks. Values are median ± MAD in ns per
operation. A dash marks an inapplicable path. Clock frequency varied
across processes. These measurements describe this host and these
inputs.

### Plan and application

| Case | n | Generic | Width 1 | Width 4 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Build, shuffle | 7 | 88.52 ± 1.12 | — | — | — | — |
| Checked, shuffle | 7 | 45.15 ± 7.40 | — | — | — | 16.48 ± 0.06 |
| Reuse, shuffle | 7 | 20.17 ± 0.58 | — | — | — | — |
| Gather, shuffle | 7 | — | 14.16 ± 0.60 | 14.96 ± 1.47 | 14.60 ± 0.85 | — |
| Build, shuffle | 65,539 | 385,430 ± 438 | — | — | — | — |
| Checked, identity | 65,539 | 49,982 ± 611 | — | — | — | 301,794 ± 1,875 |
| Reuse, identity | 65,539 | 8,187 ± 236 | — | — | — | — |
| Checked, shuffle | 65,539 | 426,365 ± 4,088 | — | — | — | 597,876 ± 2,968 |
| Reuse, shuffle | 65,539 | 64,118 ± 156 | — | — | — | — |
| Gather, rotation | 65,539 | — | 21,428 ± 46 | 15,405 ± 30 | 12,140 ± 108 | — |
| Gather, shuffle | 65,539 | — | 32,108 ± 36 | 26,147 ± 92 | 28,036 ± 216 | — |

### Stable partition

| Case | n | Generic | Width 1 | Width 4 | Earlier width 4 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Mixed | 7 | 35.89 ± 0.10 | 35.69 ± 0.20 | 33.54 ± 0.22 | 33.40 ± 0.41 | 15.91 ± 0.01 |
| Mixed | 257 | 984.7 ± 11.1 | 317.3 ± 2.7 | 162.6 ± 3.5 | 192.5 ± 1.4 | 135.2 ± 2.3 |
| All | 65,539 | 32,334 ± 782 | 75,670 ± 206 | 18,092 ± 272 | 35,894 ± 304 | 20,344 ± 40 |
| None | 65,539 | 34,264 ± 636 | 33,886 ± 252 | 14,359 ± 478 | 46,779 ± 700 | 28,486 ± 2,618 |
| Mixed | 65,539 | 731,014 ± 7,387 | 84,874 ± 516 | 58,416 ± 568 | 225,423 ± 3,762 | 181,388 ± 7,858 |
| Sparse | 65,539 | 458,312 ± 6,674 | 90,326 ± 876 | 65,868 ± 584 | 80,787 ± 1,724 | 50,863 ± 1,410 |
| Rejected first half | 65,539 | 303,477 ± 5,662 | 66,410 ± 330 | 44,594 ± 395 | 42,554 ± 418 | 22,620 ± 360 |

### Merge and runs

| Case | n | Generic | Width 1 | Width 4 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Merge, alternating | 7 | 32.67 ± 0.62 | 26.42 ± 0.55 | 16.69 ± 0.28 | 26.19 ± 1.07 | 18.76 ± 0.11 |
| Merge, disjoint | 65,539 | 121,210 ± 458 | 107,942 ± 122 | 22,207 ± 68 | 20,316 ± 291 | 179,754 ± 1,991 |
| Merge, alternating | 65,539 | 219,672 ± 1,528 | 184,829 ± 85 | 23,528 ± 239 | 18,448 ± 114 | 175,746 ± 948 |
| Merge, ties | 65,539 | 191,578 ± 402 | 158,470 ± 1,146 | 175,914 ± 6,346 | 170,356 ± 5,462 | 175,405 ± 735 |
| Merge, irregular | 65,539 | 520,044 ± 3,091 | 185,686 ± 718 | 433,600 ± 3,601 | 428,939 ± 1,994 | 679,358 ± 9,046 |
| Merge, skew | 65,539 | 269,374 ± 1,472 | 206,119 ± 7,296 | 66,222 ± 5,758 | 114,498 ± 4,356 | 87,863 ± 264 |
| Runs, one | 65,539 | 22,186 ± 332 | 22,222 ± 236 | 9,382 ± 44 | 7,428 ± 32 | 38,624 ± 3,358 |
| Runs, 65 | 65,539 | 24,024 ± 668 | 24,246 ± 266 | 10,142 ± 204 | 8,776 ± 62 | 61,082 ± 992 |
| Runs, groups of four | 65,539 | 27,250 ± 725 | 26,899 ± 1,200 | 19,590 ± 443 | 19,362 ± 164 | 84,056 ± 1,263 |
| Runs, random bits | 65,539 | 208,282 ± 4,060 | 209,040 ± 1,294 | 105,555 ± 2,241 | 62,898 ± 1,207 | 490,583 ± 15,904 |
| Runs, distinct | 65,539 | 68,684 ± 1,104 | 69,111 ± 1,268 | 76,216 ± 608 | 84,328 ± 976 | 281,985 ± 3,107 |

### One-shot replacement

| Case | n | Earlier | Direct | Boost |
|---|---:|---:|---:|---:|
| Growth, width 1 | 7 | 258.4 ± 0.6 | 50.99 ± 0.81 | 31.95 ± 0.76 |
| Growth, width 32 | 7 | 249.4 ± 0.5 | 55.46 ± 0.17 | 31.95 ± 0.76 |
| Too short, width 32 | 7 | 25.88 ± 0.59 | 25.67 ± 0.35 | 21.07 ± 0.02 |
| Growth, width 1 | 65,539 | 275,470 ± 468 | 207,052 ± 607 | 333,240 ± 4,560 |
| Growth, width 32 | 65,539 | 168,218 ± 1,092 | 184,176 ± 1,218 | 333,240 ± 4,560 |
| Delete, width 32 | 65,539 | 21,032 ± 23 | 18,458 ± 159 | 57,452 ± 168 |

Replaying a permutation saves validation and rebuilding cycle
destinations. An identity plan still pays to copy the timed input.
Numeric gathering depends on access locality. The rotation benefited
from wider groups, while the shuffle did best at a narrower width
among the displayed choices.

Delayed buffering helped uniform inputs. On this AVX2 host assigning
each lane to both cursors and advancing one also reduced the mixed
partition median. The earlier compressed-store path remained competitive
on the half-and-half pattern. Hardware compression costs on AMD remain
unmeasured.

Merge block certification works well on separated and alternating
runs. For irregular keys the width-one numeric implementation was
faster than wider blocks. Compaction also has a crossover. A long run
or random bit sequence leaves fewer boundaries to emit, while distinct
values require an output record for every input element.

Avoiding short-needle setup reduced the seven-byte growth case from
249.4 to 55.46 ns at width 32. The 65,539-byte growth case at the
same width regressed from 168 to 184 µs in this build. The scalar
growth case improved on both sizes. Keep the two paths under
measurement when changing the output-copy loop.

## Clean snapshot

The isolated Intel run left all 1,029 files unchanged during
formatting and built the package. All 312 test tasks completed.
The 309 suite summaries cover 1,556 cases with no failures or skips,
and three more tasks use assertions. All 310 example tasks passed.
The pre-existing unused variable warning in the linked-deque test
remains. No new runner emitted warnings.
