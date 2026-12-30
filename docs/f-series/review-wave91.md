# F361–F364 · Stable sampling by comparator

[Contract](../sample-sort.md#f361--sample-by-comparator) · [Boost.Sort controls](../references.md#comparator-sampling-controls) · [Verification](verification.md)

## Order and ownership

The policy fixes one key type and a strict weak order. The pinned
compiler accepted a forwarding method for passing the comparison
as a thin callback. Sampling and grouping share the numeric plans'
selection and distribution helpers. Projection runs serially
before any movement. Concurrent workers read keys and sort disjoint
index ranges. The caller applies the inverse permutation to the
original records, including move-only values.

For each of sampling, classification and grouping, 15,480 cases
matched the Boost composition. The original C++ grouping fixture
reused already grouped input across policies. After discarding
that run, we used fresh input per policy and independently grouped
the classification traces. All 720 final sorting cases matched
Boost.Sort across three policies and four worker budgets.

AMD at `3ecb613` passed 1,595 exports, 860 runners with 3,572
cases, 858 examples, ten package and export jobs, 120 portability
jobs and 307 optimized drivers. See `profiling/blue0/dec29/w91`.
The repeated-cut revision at `dbf0429` adds a test with every
sample drawn from the same equivalence class while unsampled
keys span all five classes. Both revisions passed standalone
optimized and AddressSanitizer tests on one, two, three, four
and eight CPUs. Each stress run validated 20,972,220 records per
affinity mask of four, eight, sixteen and thirty-two CPUs. Intel
passed focused tests, builds, examples and package clients for
both revisions.

## Repeated cuts

A repeated cut leaves at least one unused bucket. Store equivalent
keys there and skip their local sort. The stable scatter preserves
ties even when their representations differ. This is internal to
sorting. It preserves the public lower-bound labels and counts.

All 108 [timing variants](../references.md#comparator-timing-procedure)
agreed across hosts and revisions within each mode and size. With
262,147 records and a budget of four workers, paired median ± MAD
in ms over 21 samples was as follows. The stdlib column is the
pinned serial stable sort. The last column uses Boost.Sort.

| CPU and order | Stdlib | Original | Repeated cuts | Boost |
|---|---:|---:|---:|---:|
| AMD descending | 8.98±0.0054 | 14.1±0.17 | 13.8±0.2 | 3.07±0.016 |
| AMD modulo five | 18.1±0.014 | 10.8±0.31 | 8.90±0.19 | 1.60±0.0099 |
| AMD zero-heavy | 4.78±0.0035 | 10.5±0.031 | 4.91±0.046 | 0.571±0.0099 |
| Intel descending | 22.1±0.062 | 32.9±1.4 | 33.2±0.59 | 4.10±0.22 |
| Intel modulo five | 49.2±0.12 | 28.3±0.052 | 21.7±0.08 | 2.06±0.049 |
| Intel zero-heavy | 12.4±0.052 | 25.8±0.56 | 9.59±0.22 | 1.15±0.09 |

The change helped both tie-heavy inputs. Scattered random keys
show little difference. More workers still buy little for the
zero-heavy input. With one worker the revised medians were 4.92
and 9.51 ms respectively. The Boost implementation won these
six comparisons. The pinned serial sort beat both native sample
versions on random descending keys.

For the same size, constructing eight buckets on AMD took 0.473
µs versus 0.364 µs in the Boost composition. Counting took 2.67
versus 2.47 ms and grouping 5.63 versus 7.21 ms. Intel construction
took 1.37 versus 0.425 µs, counting 6.64 versus 2.56 ms and
grouping 11.8 versus 8.89 ms. These are medians after the change.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD original | 2.87 | 323912 | 67070 | 44108 |
| AMD revised | 2.93 | 315268 | 69246 | 42896 |
| AMD Boost | 4.30 | 459944 | 272708 | 16340 |
| Intel original | 5.58 | 341652 | 68013 | 56616 |
| Intel revised | 5.64 | 341100 | 70501 | 54444 |
| Intel Boost | 10.06 | 517132 | 269727 | 16812 |

On both hosts the reduced native run used 331 and 472 aligned
allocations at one and two repetitions before the change, then
325 and 460. Raw files are in `profiling/F364/{amd,intel}` under
`trial1` and `trial2`, including their `paired1` subdirectories.
