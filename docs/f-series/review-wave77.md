# F305–F308 · JSON edit plans

[Contract](../json-operations.md) · [Boost.JSON composition](../references.md#composed-boostjson-edits) · [Verification](verification.md)

## Order and failure

Each command resolves its own paths on the last completed document.
Copy borrows an interval of the original preorder sequence. Move
resolves the destination after removing the source. When both paths
select cells of the same array, the relative order of every other
subtree stays fixed. The optimized path copies contiguous intervals
in their new order, leaving counts and member names intact. The
general path still builds an intermediate snapshot.

The Boost.JSON control uses pointer access and ordered container
edits. All 2,470 additions, 14,080 copies, 13,552 moves and 15,015
batch cases agreed, including failure position and rollback. Repeated
the last two sets on the optimized path. Native tests cover escaped
tokens, root edits, missing parents, descendant rejection and nested
arrays that shift after erasure.

At `58d9e31` AMD checked 1,532 exports, 804 test runners with
3,374 passing tests, 802 examples, ten package and export checks,
90 portability jobs and 293 drivers. At `2e9e4a7` the supplemental
ten package and export checks and 90 portability jobs passed.
The full F312 and F316 archives include the optimization. Intel
passed focused checks including build and packaged examples on
both revisions. See `profiling/blue0/dec29/w77*`.

## Same-array moves

Use the [batch procedure](../references.md#json-batch-timing-procedure)
with [json_batch.mojo](../../benchmarks/json_batch.mojo). Use the
original driver on both revisions. On an idle pinned core alternate
old and new binaries, running the same Boost control after each pair.
Discard the first process per binary, then keep three processes
with two warmups and seven samples each. The 28 operation/size
checksums agree across revisions and hosts. Boost covers 24 of them.
Times below are median ± MAD in µs per complete operation.

| Rows and operation | AMD original / optimized | Intel original / optimized |
|---|---:|---:|
| 3, move first to end | 0.717±0.012 / 0.381±0.013 | 0.636±0.005 / 0.341±0.003 |
| 257, move first to end | 4.49±0.033 / 2.28±0.017 | 5.15±0.23 / 2.50±0.068 |
| 4,099, move first to end | 60.39±0.33 / 29.47±0.12 | 91.30±2.10 / 44.28±0.72 |
| 4,099, five edits | 180.14±0.43 / 148.55±0.55 | 265.68±3.74 / 222.93±4.98 |

The savings are specific to removing one materialization. At
4,099 rows a cross-parent move still took 60.1±0.18 µs on AMD
and 87.7±0.96 µs on Intel. The Boost single-copy control took
23.0±0.49 and 14.8±0.04 µs. A complete five-step plan remains
more expensive than editing a single Boost copy in place
(23.5±0.14 and 16.2±0.03 µs). The command construction alone
took 80±0 and 79±5.5 ns in the same case.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD original | 4.19 | 395268 | 167762 | 13824 |
| AMD optimized | 4.28 | 395772 | 171458 | 13824 |
| AMD Boost | 5.29 | 464896 | 430650 | 11776 |
| Intel original | 8.32 | 425420 | 168021 | 21844 |
| Intel optimized | 8.44 | 411368 | 171965 | 21700 |
| Intel Boost | 14.43 | 523468 | 455796 | 13788 |

Both hosts counted 987 and 1,416 aligned allocation calls in the
original reduced workloads at one and two repetitions. The optimized
counts were 855 and 1,218. The incremental count fell by 66 across
the reduced workload. See `profiling/F308/{amd,intel}/trial{1,2}/`
and `paired1/` within each run.
