# F021–F024 · Streaming summaries

[Paired covariance, weighted observations, rolling variance and P²](../streaming-summaries.md)
cover two different SIMD layouts. Bulk pair and weight ingestion split
one stream into lanes with a balanced merge. Trailing windows and P²
retain serial dependencies within each column and update independent
columns together.

## Shared state and storage

- [RunningStats](../statistics.md) supplies the centered update, block
  correction and a trait-based reduction. The two factors of each
  correction also give the paired cross term. The existing partition
  cost calculation discards those factors and keeps the original
  centered recurrence.
- A weighted summary keeps a positive-row count, mass, anchor, offset
  and centered sum of squares. A paired summary stores two marginals
  and the centered cross product. Both keep O(1) state and use O(w)
  scratch for w lanes. Neither stores input spans.
- A window grows two stacks on demand. A new row occupies w doubles,
  an older suffix occupies 3w. Retain the stack capacities across
  transfers. Reversing the remaining rows costs linear time only when
  the older stack is exhausted. This design handles the expiry of a
  spike without subtracting its squared deviation.
- P² stores 5w heights and 5w positions. All lanes share the probability,
  three desired positions and count. Marker adjustments within a column
  must proceed left to right. There is no heap allocation in an update.
- [ForwardList](../forward-list.md) now supports borrowing a successor
  from its predecessor. Relinking, erasure and borrowing share the same
  successor check. This addresses the cursor cost observed in
  [wave 5](review-wave05.md).

## Reference checks

All 229,496 rows of the [Boost.Accumulators panels](../references.md#streaming-summary-panels)
passed on Intel. The table gives the largest absolute difference divided
by max(1, |reference|) across every numeric output. Counts, row indexes
and alignment of cases matched exactly. CSV hashes differ where decimal
formatting differs, including integer-valued doubles.

| Operation | Rows | Maximum normalized error |
|---|---:|---:|
| Paired moments and correlation | 16,396 | 6.00×10⁻¹⁵ |
| Weighted mean and variance | 16,396 | 6.00×10⁻¹⁵ |
| Rolling sample variance | 98,496 | 2.22×10⁻¹⁴ |
| P² quantiles | 98,208 | 0 |

| Panel | Native CSV SHA-256 | Boost CSV SHA-256 |
|---|---|---|
| F021 | `05a52fb2e6ed3bba13799c3f46e68b046ad3bb22bd6ffa98df81888609bf1ad9` | `f89451c7d6afac6905852bad5ba26beeed715cf5bce7b3aef709ae255a0da002` |
| F022 | `c7365cae36232b8e9798b3452d3515cb6a02f36ebd78160b2c81509d090596e8` | `4f201f22bd24753400fc71e23f8334d0eeb8b24d1e63d25b5603358b7d7a021c` |
| F023 | `79476c7572ca0746ea07cb5989b601061da9332dd505189633a06b93abe45653` | `481a23fa4f17a053b3d4e37931d10ee14cde73d0dbef86d7899ab11c7b685f47` |
| F024 | `ea3cf50fa8d3d32a44edb6431093adebfa0a61110680d63e4a8f63f6d59607f7` | `557e291667ccdc0eb6684cce83727d982fadfd5bdbbaf6add7e1f21ef6a0ab76` |

The forward-list replay matched all 10,240 previous Boost rows.
Three compile checks rejected a successor reference across clearing,
reserving or popping. The streaming checks reject invalid widths,
element types and mismatched row widths. Direct models include every
split of translated inputs, repeated integer weights, weights with an
underflowing ratio, every moving window around large spikes, and
sorted ranks of the five-marker estimates.

## Measurement protocol

Use the Intel Core Ultra 7 255H P core at logical CPU 3, AVX2, powersave,
Mojo 1.3.0 (421b1046) and G++ 16.2.1 with the locked configuration and
[flags and reference revisions](../references.md#streaming-summary-panels).
Run one program at a time under `taskset -c 3`. Run a preliminary native
process, then rotate executable order over three processes each. Within
a process discard two warmup samples and retain seven. Use the median
and median absolute deviation across 21 samples and compare ratios of
medians within each native process. Frequency variation limits comparisons
between executables. Save CSVs under `profiling/F020/intel/` through
`profiling/F024/intel/`.

Use n = 7, 257, 4,099 and 65,539. Prepare the [deterministic inputs](../../benchmarks/summary_inputs.mojo)
outside timing. Consumption adds |v|+v/8 for each measured value v.
Check workload, repetitions, width, finite positive duration and checksum
for every sample. Allow a normalized checksum error of 2×10⁻¹⁰. Use
centered two-pass arithmetic, rolling integer sums and squares in units
of 1/64, and independent three-point Lagrange interpolation of the P²
markers. Check the linked-list sums exactly.

- [Paired](../../benchmarks/paired_stats.mojo) and [weighted](../../benchmarks/weighted_stats.mojo)
  runs use the first three distributions of the reference panel. Compare
  individual updates, bulk ingestion at widths 1, 2, 4 and 8, and a
  separate merge of precomputed summaries of consecutive blocks of up
  to 64 rows. Allocate the summaries for the merge before starting the
  clock. The other paths include initialization. Consume the two means,
  both population variances and population covariance, or weighted mean,
  population variance and mass. Repeat max(2, floor(8192/n)) times.
- [Rolling variance](../../benchmarks/rolling_variance.mojo) and
  [P²](../../benchmarks/p_square_quantile.mojo) process eight columns
  using consecutive groups of 1, 2, 4 and 8. Give each group its own
  contiguous sequence of n rows. Use distribution zero at all three
  parameters, then distribution one at the middle parameter. Include
  state creation, growth and disposal. Consume every sample variance
  starting with row two and every P² estimate starting with row five,
  counting from one. Repeat max(1, floor(1024/n)) times. Boost processes
  the same eight columns individually.
- Replay [list transfers](../../benchmarks/forward_list.mojo) with the
  wave 5 setup and all original integer checksums. Add mode 6 with the
  same n transfer pairs as mode 4. In place of acquiring and indexing
  the successor cursor, read `value_after(anchor)`. Keep reservation and
  positioning outside the timed interval.

## Selected medians in ns per complete workload

### Paired and weighted rows

| Workload | n | Individual | Width 1 | Width 4 | Width 8 | Prepared merge | Boost |
|---|---:|---:|---:|---:|---:|---:|---:|
| Paired, varied | 7 | 76.96 ± 0.22 | 38.59 ± 0.026 | 66.98 ± 0.26 | 51.69 ± 0.057 | 21.43 ± 0.12 | 40.59 ± 0.069 |
| Paired, varied | 257 | 2,325 ± 7.4 | 506 ± 0.87 | 180 ± 0.77 | 219 ± 2.4 | 79.42 ± 0.74 | 1,846 ± 3.5 |
| Paired, varied | 65,539 | 587,359 ± 962 | 122,395 ± 22 | 31,510 ± 13 | 31,386 ± 1,675 | 13,838 ± 15 | 473,052 ± 314 |
| Paired, ties | 65,539 | 587,218 ± 818 | 122,400 ± 22 | 31,512 ± 9.5 | 31,316 ± 760 | 13,848 ± 14 | 473,074 ± 228 |
| Paired, linear | 65,539 | 587,036 ± 838 | 122,385 ± 24 | 31,518 ± 15 | 29,737 ± 102 | 13,848 ± 10 | 473,012 ± 350 |
| Weighted, varied | 7 | 59.9 ± 0.026 | 49.57 ± 0.013 | 65.55 ± 0.36 | 75.62 ± 0.015 | 19.54 ± 0.017 | 18.71 ± 0.034 |
| Weighted, varied | 257 | 1,817 ± 0.9 | 1,460 ± 0.81 | 200 ± 0.77 | 282 ± 1.2 | 70.42 ± 0.39 | 1,274 ± 2.3 |
| Weighted, varied | 65,539 | 462,158 ± 900 | 370,276 ± 164 | 35,118 ± 76 | 47,410 ± 43 | 11,172 ± 53 | 332,058 ± 150 |
| Weighted, ties | 65,539 | 451,714 ± 164 | 371,425 ± 84 | 46,010 ± 64 | 58,658 ± 182 | 11,068 ± 33 | 301,682 ± 143 |
| Weighted, linear | 65,539 | 461,977 ± 1,144 | 369,902 ± 352 | 35,076 ± 38 | 47,418 ± 226 | 11,075 ± 42 | 332,076 ± 193 |

### Eight independent streams of n rows

| Workload | n | Width 1 | Width 2 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Window 17, varied | 7 | 1,238 ± 5.5 | 642 ± 4 | 346 ± 2.3 | 225 ± 2.1 | 403 ± 1.6 |
| Window 17, varied | 257 | 31,693 ± 167 | 14,096 ± 39 | 7,565 ± 21 | 5,603 ± 27 | 12,448 ± 87 |
| Window 2, varied | 65,539 | 4,018,175 ± 9,374 | 2,208,734 ± 2,608 | 1,329,240 ± 3,494 | 1,135,769 ± 3,858 | 3,201,715 ± 10,225 |
| Window 17, varied | 65,539 | 7,611,214 ± 20,084 | 3,289,621 ± 5,020 | 1,766,813 ± 4,153 | 1,333,078 ± 1,672 | 4,085,909 ± 25,536 |
| Window 257, varied | 65,539 | 7,985,125 ± 3,306 | 3,354,737 ± 2,277 | 1,777,173 ± 3,140 | 1,495,327 ± 4,264 | 4,280,552 ± 19,712 |
| Window 17, ties | 65,539 | 7,600,579 ± 16,114 | 3,287,540 ± 5,001 | 1,768,076 ± 7,086 | 1,333,755 ± 2,601 | 2,776,773 ± 15,411 |
| P² 0.5, varied | 7 | 963 ± 0.88 | 446 ± 0.7 | 255 ± 7.4 | 168 ± 0.51 | 639 ± 0.37 |
| P² 0.5, varied | 257 | 37,347 ± 2,051 | 23,271 ± 109 | 15,687 ± 46 | 12,564 ± 385 | 67,891 ± 522 |
| P² 0.125, varied | 65,539 | 9,196,879 ± 25,021 | 6,907,216 ± 27,186 | 4,837,434 ± 17,312 | 4,126,031 ± 9,949 | 16,449,801 ± 34,462 |
| P² 0.5, varied | 65,539 | 12,273,403 ± 27,149 | 7,951,159 ± 3,794 | 4,771,558 ± 4,702 | 3,706,068 ± 2,077 | 18,158,972 ± 41,614 |
| P² 0.9, varied | 65,539 | 9,242,636 ± 10,604 | 6,559,729 ± 7,184 | 4,886,735 ± 4,261 | 3,844,179 ± 4,076 | 16,569,104 ± 48,077 |
| P² 0.5, ties | 65,539 | 10,123,858 ± 24,760 | 6,793,232 ± 13,789 | 4,679,180 ± 39,441 | 3,428,950 ± 1,465 | 16,892,212 ± 7,741 |

### Forward list

| Workload | n | Read by cursor | Borrow successor |
|---|---:|---:|---:|
| Transfer pairs | 7 | 201 ± 0.11 | 62.87 ± 1.2 |
| Transfer pairs | 257 | 7,380 ± 3.4 | 2,137 ± 13 |
| Transfer pairs | 4,099 | 119,071 ± 1,439 | 36,108 ± 1,129 |
| Transfer pairs | 65,539 | 1,893,035 ± 5,321 | 547,645 ± 3,250 |

## Interpretation

All 10,500 timing records passed. This includes earlier paired and
weighted builds and both forms of list access. The largest normalized
checksum difference was 4.60×10⁻¹² or less. The ranges below compare
within-process medians.

- On seven rows the width-one bulk call beat widths four and eight
  for both paired and weighted moments. At 65,539 varied rows,
  width four reduced time by factors of 3.88–3.89 for paired rows
  and 9.99–10.57 for weighted rows. The latter compares two different
  generated loops and includes the scalar dependency chain and branches.
  It cannot be attributed to lane count alone. Width four also won on
  zero-weight rows mixed with ties. Prepared merge time excludes reading
  and summarizing the original observations.
- Grouping independent columns helped even with seven rows. At 65,539
  varied rows per column and window length 17, width eight took about
  1/5.7 of the width-one time. For the median estimate the corresponding
  factor was 3.23–3.32. The three interior markers still need ordered
  corrections.
- On 65,539 transfer pairs the cursor workload took 3.43–3.47 times
  as long as direct successor access. Both execute the same checked
  relinks. Hold a cursor when a position must survive an edit and
  borrow for immediate use.

### Implementation trials

Use the same inputs and iteration counts, rotating the first variant
on each sample and retaining three processes. Validate each checksum
against the model and require identical checksums among the variants.

1. For the weighted recurrence compare unconditional masked selection,
   a branch on a new heavier group, and a branch on a new heavier group
   or zero weight. Repeat the individual and all four bulk workloads.
   All 3,780 checksums passed, as did full prefix replays. The third
   variant kept the current anchor in the common positive case. At
   65,539 varied rows, width four, the unconditional variant took
   1.75–1.76 times as long. With zero weights mixed in at width eight,
   the ratio was 0.99–1.09. Retain the combined branch.
2. For individual updates compare compiler defaults, forced inlining of
   only the private push, and forced inlining of push, state checks,
   updates and merges. All 1,512 checksums passed. At 65,539 paired
   rows the default took 1.37–1.41 times as long as the push-only
   variant. The latter added 320 bytes of executable text to the
   66,177-byte driver build as measured by GNU `size`. Forcing all
   five paths added 4,571 bytes and took longer. Keep push-only
   inlining for pairs. For weights, forcing just the push slowed the
   same input sizes. Forcing all five gave a smaller gain of about
   5–6% with 1,075 additional bytes over 59,917. Keep the compiler's
   decisions for these methods.

## Validation

Intel passed 24 new cases, 51 regression cases and nine forward-list
cases. Generic x86-64 ran the 24 new cases plus 25 shared regression
cases. Eleven invalid specializations, row types or borrows were
rejected. Source and package examples agreed. The cross builds target
generic AArch64, Cortex-A78 and Zen 5. Native AMD and Apple checks
remain open.

An isolated Intel checkout built a 4,201,924-byte package with the
unchanged lock. Formatting preserved all 1,065 Mojo files. All 320
test tasks passed with 1,605 cases across 317 summaries and three
assertion-only tasks. All 318 examples ran. The existing unused
`step` warning in `test_linked_deque.mojo` remains. The source manifest
SHA-256 was `fec51277bfd2358f6a526bb7d30705a8cc6f4d34bafb220429761352c3919818`
and the files still matched at the end.
