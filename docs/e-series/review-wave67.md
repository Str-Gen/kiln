# E265–E268 · Weighted tails

[API and bounds](../weighted-tails.md) · [Reference procedure](../references.md#boostaccumulators-weighted-tails) · [Driver](../../benchmarks/weighted_tails.mojo)

Retain one ordered record for the sample and all associated columns.
This keeps tie decisions stable across heap updates, replacement
and snapshots. Use the cut index for quantiles. If many means on
the same data are needed, `index_means=True` trades snapshot work
and memory for exact prefix reuse. The arithmetic checks limit
that benefit to representable products and sums. With arbitrary
floating data the index may stop on the very first row.

## Evidence

All 27 source cases and four examples passed on Intel and AMD.
Both packages passed all eight clients. Generic x86-64 and
AddressSanitizer runs also passed and AArch64 Linux objects compiled
on AMD. Arm execution remains unverified. Four compile probes
reject negative column counts, missing or mismatched variates and
a column query on scalar data. The original AMD wave at `8207da5`
passed 3,226 tests, three standalone checks, 734 examples and
eight package clients before adding the optional index. The
indexed revision at `261e6de` passed the same coverage with 3,229
test cases in the full locked AMD suite.

The exact comparisons cover signed cancellation, dropped rows,
equal keys, dyadic ties, rounded complements, zero denominators
and binary64 exponent extremes. An additional 178,176 indexed
queries reproduced the unindexed integer models including errors.
No Boost equivalent for weighted fractional interpolation was
identified. Only whole rows and quantiles have direct comparisons.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/weighted_tails.mojo` at `261e6de`. For Boost use
the same Accumulators types as the reference panel with count,
weighted quantile, absolute and relative means in one accumulator.
Prebuild inputs and keep both associated columns attached to every
row. Use n = 64, 1,024 and 8,192 with lower-tail capacity n/4.
Reset the reference generator to 20261230 per size. Replace 256 in
the distinct-key rule with n. For row i use (4 + i mod 4)/4 for w
and (3x−5, i−7) for the columns. Every product and partial sum
on this panel is representable. Neither implementation drops a
row required by the timed queries.

Use two untimed batches followed by seven measured batches in
each of three processes, swapping program order in the middle
pair. On CPU 3, time ingestion including disposal, ingestion with
the first query, and independent snapshot creation at
max(12, floor(32768/n)) repetitions per batch. For steady state
reuse the snapshot or prime Boost's lazily sorted cache. Cycle
p = 1/128 through 16/128 for 8,192 cuts per batch and
min(512, max(64, floor(131072/n))) means. Consume counts or
rounded sums of outputs scaled by 64. Across the two hosts all
2,772 measured batches matched their applicable checksums.

## Results

Median ns per operation ± median absolute deviation for 8,192
rows. Columns show the two-column result. The indexed option
affects only snapshots and queries. A dash denotes an unmatched
operation.

| Operation | AMD default | AMD indexed | AMD Boost | Intel default | Intel indexed | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Ingest | 159745 ± 1632 | — | 158519 ± 2168 | 219782 ± 2800 | — | 197238 ± 2972 |
| Ingest and first cut | 266785 ± 1495 | — | 243156 ± 5458 | 329117 ± 1890 | — | 254414 ± 3462 |
| Snapshot | 33291 ± 159 | 57915 ± 109 | — | 98111 ± 2646 | 116709 ± 2060 | — |
| Cut | 9.52 ± .01 | 9.52 ± .01 | 252 ± .47 | 11.21 ± .01 | 11.20 ± .15 | 228 ± .27 |
| Whole mean | 4672 ± 5 | 12.20 ± .00 | 475 ± .48 | 5046 ± 7 | 13.17 ± .14 | 443 ± 2 |
| Columns | 11569 ± 15 | 16.75 ± .00 | 9972 ± 267 | 12409 ± 74 | 19.50 ± .25 | 7680 ± 58 |
| Relative columns | 11589 ± 11 | 16.75 ± .02 | 10022 ± 57 | 12526 ± 85 | 19.70 ± .33 | 8053 ± 223 |
| Coherent mean | 4966 ± 8 | 18.63 ± .16 | — | 5334 ± 21 | 17.80 ± .17 | — |
| Coherent columns | 12070 ± 9 | 29.41 ± .02 | — | 12939 ± 117 | 24.58 ± .11 | — |

The exact default mean costs more than Boost's ordinary floating
sum. At these medians the additional snapshot scan pays back
after about six whole-mean queries on AMD or four on Intel.
At n = 64 and 1,024 the indexed whole-mean medians were 4.7 and
8.5 ns on AMD, 4.9 and 8.8 ns on Intel. The corresponding Boost
medians were 12.4 and 68.6 ns, 8.6 and 59.3 ns. These observations
apply to the specific short cycle and exact input distribution.

## Memory and compilation

For one 8,192-row input at p = 1/8, trace
`KGEN_CompilerRT_AlignedAlloc` through non-inlined wrappers at
optimization level 3. Both hosts recorded 12 calls requesting
163,800 bytes during ingestion. The snapshot used four calls for
98,452 bytes, plus one 65,536-byte buffer when indexed. Cuts
allocated nothing. Default whole and coherent means used 7 and
17 calls. Columns used 15 absolute, 16 relative and 31 coherent.
The indexed queries allocated nothing on this panel. Intel
heaptrack recorded 2,626,815 calls across the entire Boost driver
including setup, warmup and temporary vectors. The 4 KiB retained
at exit came from the libc output buffer.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 1.93 | 393732 | 85430 | 12032 |
| AMD Boost | 1.57 | 418048 | 47060 | 11776 |
| Intel Mojo | 2.99 | 416104 | 87390 | 19328 |
| Intel Boost | 2.69 | 612520 | 34287 | 13624 |

The earlier Mojo driver without indexed runs had 77,521 and 79,541
text bytes on AMD and Intel respectively. Builds include different
sets of operations. Logs, CSV and allocation traces are under
`profiling/blue1/dec29/` in `b67*` and `alloc67*`.
