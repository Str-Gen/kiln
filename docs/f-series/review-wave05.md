# F017–F020 · Ordering and indexes

Use [stable radix ordering](../radix-ordering.md) for variable-length
keys and floating-point records. [Single-pass selection](../single-pass-selection.md)
consumes a stream into a bounded sorted result. The
[singly linked list](../forward-list.md) implements both borrowed
traversal and an owning iterator that feeds selection directly.

## Shared implementation

- Factor signed radix sorting's counting pass and source cycles into
  [one helper](../../src/datastructures/_radix.mojo) for both key types.
  Avoid index buffers for already sorted floats and count only varying
  bytes. On short byte lists, use stable insertion before allocating
  scratch. For larger sets cache the next digit during counting.
- Use the existing selection heap primitives for a stream of movable
  values. SIMD filters groups of integers against the current cutoff.
  Relinking remains scalar. Reuse arena identity, retirement and free
  slots with one removal path for an already validated live index.
- A trial list iterator held a pointer to the owner. The pinned compiler
  allowed it to outlive `clear()`. The public implementation borrows the
  arena slots with an owned interior origin. Compile checks now reject
  stale iterators after clearing or growing the list, as well as a live
  reference from the iterator across a clear. Borrowed traversal avoids
  acquiring a separate identity token on every step.

## Correctness

The [Boost panels](../references.md#ordering-and-index-panels)
matched 324,080 complete lines on Intel. The comparison domains cover
unsigned byte content, finite floating-point bits, input-iterator
consumption and stable tagged prefixes, and every live node after
each valid edit.

| Panel | Rows | SHA-256 |
|---|---:|---|
| Byte string order | 38,660 | `69ec1215ce94f516a7705aebeeb97a70ce113e6f25f4194ba4841cbf9a807326` |
| Float order | 77,320 | `6e655a76fb07e0a013c549e977209d7832d3f3fc5d5e6c1ffe689f61fe9b81a7` |
| Single-pass selection | 197,860 | `480817cc1ff1f6928d9aeae9d70e15bf31d9f61de0ef25f52d1aff5e6732dca3` |
| Forward list | 10,240 | `31e07ffbda6c393ad25dcf2f18b7e31de965bbd3eb87f5de76d1b8d756099adb` |

The native checks add exact stable indices, suffix tables, NaN payloads,
signed zeros, projection counts, invalid capacities, unaligned spans,
single-byte variations, late inversions, stale positions and move-only
destruction counts. All 24 focused tests and 45 related regression
cases passed. Eleven compile-time rejections cover widths, types,
copying and invalidated borrows. Eleven related examples agreed between
source and package runs. The four test runners and the replacement
runner also passed with generic x86-64 code generation. Generic AArch64,
Cortex-A78 and Zen 5 objects are build checks. Native blue0 and ARM
execution remain outstanding.

## Measurements

Use an Intel Core Ultra 7 255H P core, logical CPU 3, AVX2, powersave,
Mojo 1.3.0 (421b1046) with host defaults and
`-O3 --fp-mode contract=off -I build`. Use G++ 16.2.1 with
`-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` and the
Boost revisions above. Pin each driver with `taskset -c 3`. Run one
native warm process, then three separate processes per implementation,
rotating order. For each configuration discard two samples per process
and keep seven. Report median ± median absolute deviation over 21
samples per configuration. Require positive finite durations, all
expected repetitions and exact checksums against simple models. Timing
includes temporary allocation and destruction. Retain all results at
a compiler barrier. Cross-process frequency variation limits comparisons
between binaries. Keep raw CSVs under `profiling/F017/intel/` through
`profiling/F020/intel/`.

Reuse the correctness generators with n = 7, 257, 4,099 and 65,539.
Each sample repeats max(2, floor(budget/n)) times. Three probes mean
first, middle at index floor(length/2) and last. The earlier sort builds
predate the digit cache, short-input allocation change and varying-byte
mask. The zero-width labels in CSV denote the alternatives below.

- [Byte strings](../../benchmarks/byte_string_order.mojo), budget 8192.
  Build and dispose of an order over the same immutable keys. Use stdlib
  stable index sorting at width zero, radix widths 1, 8, 16, 32, 64
  and Boost index spreadsort. For the three output keys sum zero for
  empty, otherwise length plus 17 times the first byte plus the last.
- [Float sorting](../../benchmarks/float_sort.mojo), budget 32768.
  Include copying the input, use stdlib stable sort at width zero,
  radix widths 1, 2, 4, 8, 16 and Boost float spreadsort. In modes
  0 through 4 use Float32, in 5 through 9 Float64. At each probe
  XOR unsigned bits u with u shifted right by 16, 32 and 48 bits.
  Add the low 31 bits.
- [Selection](../../benchmarks/partial_sort_copy.mojo), budget 8192.
  Use k in 1, min(n,33), max(1,floor(n/4)), n+3. Use width zero for
  a single-pass source and 1, 4, 8, 16 for a borrowed span. Give Boost
  a fresh vector sized min(n,k). Compare ascending integer results with
  indistinguishable ties. Sum the length and three probes.
- [Forward list](../../benchmarks/forward_list.mojo), budget 4096.
  Push n through 1 at the front. Time fresh construction using
  ordinary growth and separately with n+1 reserved native slots,
  consuming length and first value. Prepare other inputs, the head
  predecessor and the middle cursor outside timing. Sum every value
  when traversing by borrowed loop or native checked cursor. Measure
  n head push/pop pairs, summing removed values. For n transfer pairs,
  move the head after the middle, read that successor, then return it.
  Boost uses ordinary nodes and iterator positions on valid inputs.

## Replacement follow-up

Recheck [byte replacement](../byte-search.md) after the
[earlier growth regression](review-wave04.md). All 50,442 original
rows still agree. Compare the earlier append loop, direct disjoint copies
into an exact-size output, and a trial that inlines short copies using
two overlapping stores of the same bytes. Retain direct copies. Both
trials avoid zero filling a substitution buffer. Rotate all three versions
within each sample to reduce clock variation. Use the same input offsets,
checksums, repetition counts and widths as [wave 3](review-wave03.md)
and retain 21 observations per configuration. Verify every checksum
against the original Boost driver. Raw files are under `profiling/F011/intel/`.

## Selected medians in ns per operation

### Radix order

| Workload | n | Pinned stable | Width 1 | Wide | Earlier wide | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Bytes, varied | 7 | 57.94 ± 0.58 | 67.31 ± 3.8 | 36.74 ± 0.2 | 137 ± 1.6 | 71.31 ± 0.72 |
| Bytes, varied | 65,539 | 14,554,414 ± 30,485 | 781,210 ± 3,232 | 795,384 ± 2,462 | 918,580 ± 5,717 | 7,562,370 ± 13,720 |
| Bytes, long prefix | 65,539 | 262,714,342 ± 1,371,859 | 8,401,080 ± 97,186 | 2,390,032 ± 91,172 | 2,712,846 ± 74,490 | 122,412,144 ± 1,259,090 |
| Bytes, repeated | 65,539 | 8,999,715 ± 15,322 | 647,052 ± 10,514 | 710,611 ± 9,698 | 733,968 ± 9,752 | 1,135,690 ± 1,250 |
| Bytes, all zeros | 65,539 | 25,490,389 ± 62,154 | 16,540,900 ± 64,862 | 15,735,284 ± 49,582 | 18,432,882 ± 132,562 | 18,269,065 ± 678,124 |
| Bytes, fixed | 65,539 | 20,943,732 ± 192,725 | 2,324,130 ± 11,660 | 2,308,329 ± 29,529 | 2,286,735 ± 68,221 | 6,426,300 ± 114,910 |
| Float32, fractions | 7 | 48.55 ± 0.15 | 134 ± 0.44 | 136 ± 0.79 | 130 ± 1.1 | 24.28 ± 0.19 |
| Float32, fractions | 65,539 | 5,698,090 ± 11,596 | 1,825,738 ± 8,084 | 1,735,024 ± 19,976 | 1,781,381 ± 11,464 | 2,456,546 ± 23,258 |
| Float32, bits | 65,539 | 5,789,418 ± 32,675 | 1,615,790 ± 5,975 | 1,543,820 ± 12,236 | 1,567,246 ± 11,206 | 2,217,895 ± 14,672 |
| Float64, fractions | 65,539 | 5,812,946 ± 12,006 | 3,595,372 ± 15,302 | 3,218,526 ± 10,630 | 3,213,596 ± 17,412 | 2,794,418 ± 17,196 |
| Float64, repeated | 65,539 | 5,658,181 ± 16,585 | 3,776,806 ± 11,517 | 3,383,388 ± 8,016 | 3,404,098 ± 21,478 | 715,054 ± 7,804 |
| Float64, bits | 65,539 | 5,913,268 ± 10,237 | 3,298,174 ± 6,792 | 2,901,530 ± 11,902 | 2,903,932 ± 15,744 | 2,241,713 ± 15,427 |
| Float64, sorted | 65,539 | 2,620,486 ± 13,713 | 149,562 ± 1,588 | 77,931 ± 772 | 145,806 ± 1,711 | 68,006 ± 210 |

Wide uses 32 bytes, eight Float32s or four Float64s per group.

### Selection

| Workload | n | Iterator | Width 1 | Width 4 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Random, k = 1 | 7 | 64.27 ± 0.17 | 64.76 ± 0.12 | 65.26 ± 0.098 | 64.79 ± 0.15 | 19.04 ± 0.027 |
| Random, k = 1 | 65,539 | 48,521 ± 162 | 38,396 ± 86 | 19,881 ± 182 | 12,950 ± 27 | 33,720 ± 14 |
| Random, k = 33 | 65,539 | 63,126 ± 1,131 | 50,168 ± 1,158 | 29,892 ± 1,780 | 24,791 ± 1,990 | 40,138 ± 316 |
| Decreasing, k = 33 | 65,539 | 1,890,600 ± 2,489 | 1,937,936 ± 7,651 | 1,956,954 ± 6,517 | 2,012,788 ± 9,292 | 1,427,664 ± 942 |
| Repeated, k = 33 | 65,539 | 56,088 ± 2,912 | 44,646 ± 1,168 | 21,532 ± 176 | 14,754 ± 100 | 35,600 ± 56 |
| Random, k = n/4 | 65,539 | 9,040,550 ± 21,037 | 9,347,491 ± 56,339 | 9,413,894 ± 20,832 | 9,458,804 ± 48,194 | 3,034,718 ± 14,158 |
| Random, k > n | 65,539 | 18,507,063 ± 26,018 | 18,638,922 ± 22,928 | 18,637,944 ± 22,037 | 18,632,343 ± 21,083 | 5,039,568 ± 26,996 |

### Lists

| Workload | n | Kiln | Boost |
|---|---:|---:|---:|
| Build | 257 | 7,066 ± 916 | 4,958 ± 40 |
| Reserved build | 257 | 6,580 ± 22 | — |
| Borrowed sum | 257 | 908 ± 1.7 | 409 ± 0.67 |
| Head pairs | 257 | 9,428 ± 222 | 2,044 ± 141 |
| Transfer pairs | 257 | 16,158 ± 764 | 526 ± 7.2 |
| Cursor sum | 257 | 13,936 ± 646 | — |
| Build | 65,539 | 2,034,517 ± 3,650 | 1,310,330 ± 82,846 |
| Reserved build | 65,539 | 1,639,928 ± 1,324 | — |
| Borrowed sum | 65,539 | 230,795 ± 1,205 | 120,554 ± 684 |
| Head pairs | 65,539 | 2,405,954 ± 56,029 | 552,995 ± 11,005 |
| Transfer pairs | 65,539 | 4,139,032 ± 189,572 | 114,333 ± 3,266 |
| Cursor sum | 65,539 | 3,542,890 ± 179,710 | — |

### Replacement at width 32

| Workload | n | Earlier | Direct copies | Inline small |
|---|---:|---:|---:|---:|
| One-shot growth | 7 | 58.56 ± 0.23 | 51.02 ± 0.39 | 51.05 ± 0.36 |
| One-shot growth | 65,539 | 183,941 ± 1,652 | 127,867 ± 352 | 128,020 ± 754 |
| Compiled growth | 65,539 | 184,448 ± 1,237 | 128,377 ± 1,211 | 128,076 ± 362 |
| Substitute | 65,539 | 3,320 ± 29 | 2,008 ± 23 | 1,997 ± 12 |
| Shrink | 65,539 | 64,017 ± 215 | 63,342 ± 116 | 63,685 ± 66 |
| Delete | 65,539 | 18,516 ± 120 | 16,571 ± 287 | 16,549 ± 339 |

## Interpretation

All 27,300 timing records and 12,600 additional replacement records
passed the checksum and coverage checks. Consider ratios of medians
within each process for the 65,539-element workloads.

- On the 257-byte common prefix, width 32 took 1/3.35 to 1/3.61 of the
  width-one time. For repeated short keys the width-one path won
  instead. Prefix comparisons are a smaller part of the latter work.
- The sorted Float64 case took 1.89–1.93 times as long at width one as
  at width four. Scrambled inputs still require distribution passes and
  the final index cycles. The stable stdlib call has less setup work
  on seven numbers.
- Width 16 reduced selection time by a factor of 2.95–2.99 for random
  k = 1. For decreasing inputs at k = 33 every group contains candidates
  and width 16 added about 4% to scalar time. A large k leaves little
  opportunity for early rejection. Keep the scalar default.
- A borrowed sum took about 1/15 to 1/16 of the time of a cursor sum.
  Traversal still chases one index at a time. The transfer workload
  includes acquiring a fresh checked cursor to read the moved value
  on every pair. It does not isolate link rewrites. A useful follow-up
  is direct checked access to the next value through a predecessor.
- The new copy loop lowered one-shot growth from 184 to 128 µs at
  width 32. The earlier/direct median ratios ranged from 1.42 to 1.46.
  Inlining short transfers showed little further benefit here. Keep
  one standard copy operation per nonempty range.

## Clean snapshot

The isolated Intel run left 1,047 files unchanged during formatting
and built the package. All 316 test tasks passed. The 313 suite
summaries cover 1,581 cases with no failures or skips. Three
additional runners check assertions directly. All 314 example tasks
passed. The linked-deque test still warns about an unused loop
variable. No new runner emitted warnings.
