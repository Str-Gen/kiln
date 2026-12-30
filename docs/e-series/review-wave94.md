# E373–E376 · Mixed histogram transforms

[Contract](../mixed-transforms.md) · [Boost checks](../references.md#boosthistogram-mixed-transforms) · [Driver](../../benchmarks/mixed_transforms.mojo)

## Evidence

At `d7d3ba9` the locked AMD wave passed formatting,
build, 3,719 reported tests, three standalone runners,
842 examples and eight package clients. Intel ran the
focused source tests, examples and build, then 26
cases and four examples against the package. Generic
x86-64 and AddressSanitizer runs passed on AMD and
AArch64 Linux objects compiled for all eight clients.
Arm execution remains unverified.

All 330,300 shared fields agreed exactly with
Boost.Histogram. After changing the permutation and
reduction loops, the E293–E296 panels also matched on
1,977,722 fields. Native coverage includes ordered
merges, flows, arbitrary axis grouping including
category and integer classifiers, incomplete groups,
zero retained groups, bad factors, incompatible axes
and overflow. Compile probes rejected missing, repeated
and out-of-range dimensions and reuse after transfer.

## Method

Follow the [wave 59 configuration](review-wave59.md#reproduction),
CPU 3, three alternating process pairs, two warmup and
seven measured batches per process. Use the E293 four
axes with n = 7, 127 and 511 regular bins. Prepare a
65,537-point stream from seed 20261230 and fill a
second histogram with odd indices only. Include flows
for 26·5·6·(n+2) cells. Take max(1,65536 div cells)
calls per batch. Consume each result and probe two
corresponding positions as in the driver. All shared
checksums agreed across 2,646 measurements.

Copy measures a deep copy alone. Merge includes the
copy, using += on the Boost side. Exact coarsens axis
two by two. Tail folds axis three by three with the
remainder directed to overflow. Compare with
`algorithm::reduce`. Permutation times include copying
the Kiln table before transfer, and materializing a
new Boost projection from the original. Blocks swaps
the first two axes. Reverse reverses all four.

Median ± MAD in ns per table at n = 511.

| Operation | AMD w1 | AMD w8 | AMD Boost | Intel w1 | Intel w8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|
| Exact | 143767 ± 280 | 67672 ± 290 | 3513947 ± 1302 | 157082 ± 549 | 123834 ± 970 | 3818621 ± 7546 |
| Tail | 244219 ± 241 | 249196 ± 642 | 3501368 ± 1052 | 244284 ± 727 | 241376 ± 847 | 3801571 ± 10217 |
| Merge | 162285 ± 631 | 102485 ± 381 | 99781 ± 281 | 280250 ± 320 | 274284 ± 645 | 285307 ± 2891 |

| Operation | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Copy | 47763 ± 450 | 46059 ± 131 | 136006 ± 200 | 136910 ± 242 |
| Blocks | 156366 ± 221 | 1084738 ± 2013 | 288111 ± 553 | 2067796 ± 2596 |
| Reverse | 3010576 ± 29163 | 1098129 ± 1724 | 3644514 ± 2553 | 2114578 ± 11261 |

Collapsing unchanged trailing dimensions into one
block and using precomputed integer division cut the
block median from 5.03 ms on AMD and 9.64 ms on Intel
at `ee6803e`. Intel's earlier MAD was 3.48 ms.
Full reversal still trails Boost on both machines.
Folding consecutive innermost members once reduced
the w8 tail median from 543 and 549 µs. Width four
won this particular tail case at 193 and 211 µs.

## Cost

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.54 | 406844 | 119349 | 22528 |
| AMD Boost | 1.37 | 258740 | 86439 | 15292 |
| Intel Kiln | 4.59 | 424888 | 122154 | 31764 |
| Intel Boost | 3.07 | 311848 | 87323 | 15700 |

For n = 511 each Kiln operation made three aligned
allocations on each host. At width eight the totals
were 2,134,152 bytes for exact grouping, 1,073,352
for a partial tail and 3,201,192 for merge. Inside
the consuming permutations, copied axes used 72
bytes and the visited bits used 24 for blocks or
50,024 for reversal. No second cell array was
allocated there. Intel heaptrack recorded 1,910
calls for the entire Boost driver including setup.
