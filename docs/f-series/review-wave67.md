# F265–F268 · Writing Graphviz documents

[Contracts](../graphviz.md) · [Boost fixtures](../references.md#boostgraph-graphviz-output) · [Verification](verification.md)

## Checking the generated statements

Boost agreed on all 133,931 isolated vertices in 262 documents,
1,536 documents with varied edges, 16,808 quoted labels
and 512 documents with properties. These tests use a common
spelling. Kiln always quotes labels. Its backslash and line break
handling is for literal display. Native tests also compare a byte
model against unaligned tails and check partial output on errors.

At `b53207b`, AMD passed 1,481 unique exports, 764 runners
(3,235 tests), 762 examples, ten package and export checks,
67 portability jobs and 282 optimized benchmark builds. Intel
passed the four focused pairs, build, package examples and the
quoted path regression checks. See `profiling/blue0/dec29/w67/`.

## Document and label costs

Run the [driver](../../benchmarks/graphviz.mojo) using the
[timing procedure](../references.md#graphviz-timing-procedure).
The table gives median ± MAD in microseconds on 65,539 vertices
with two outgoing edges each. The graph is already built. Each
document gets its own output buffer.

| Work | AMD Kiln / Boost | Intel Kiln / Boost |
|---|---:|---:|
| Plain | 3,800±14 / 10,100±13 | 4,160±38 / 26,100±410 |
| Vertex and edge properties | 12,500±120 / 15,500±31 | 12,400±44 / 36,600±370 |

For a single 65,539-byte label, the rows give microseconds by
frequency of double quotes. Checksums matched for all cases.

| Host and quotes | Scalar | Width 16 | Width 32 | Width 64 | Boost |
|---|---:|---:|---:|---:|---:|
| AMD none | 45.4±0.04 | 4.49±0.03 | 2.76±0.03 | 2.01±0.03 | 2.39±0.03 |
| AMD every 257 | 54.9±0.50 | 8.68±0.02 | 7.14±0.03 | 6.31±0.04 | 43.8±0.34 |
| AMD every 8 | 120±1.4 | 82.9±0.79 | 79.8±0.14 | 81.3±0.22 | 1,230±19 |
| Intel none | 90.7±1.6 | 10.7±2.8 | 6.95±1.5 | 6.87±0.03 | 7.05±0.52 |
| Intel every 257 | 103±0.75 | 19.7±0.39 | 16.2±0.34 | 16.8±0.50 | 136±0.13 |
| Intel every 8 | 244±24 | 178±7.9 | 180±6.5 | 181±5.9 | 4,260±14 |

Long literal runs benefit most from skipping entire groups.
Frequent escapes still need ordered writes. With one quote in
65 bytes, width 32 took 37.3±0.16 ns on AMD and 38±0.27 ns on
Intel. Width 64 took 58.2±0.84 and 64.7±0.21 ns. A plain seven-byte
label cost 16.1±0.19 and 15.3±0.82 ns in scalar code versus
11.8±0.01 and 31.6±0.16 ns in Boost.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.40 / 1.58 | 103,628 / 42,264 | 28,672 / 26,972 |
| Intel | 6.37 / 3.26 | 103,819 / 40,701 | 36,080 / 29,096 |

The driver includes all five widths as well as both document
policies. One and two repetitions of the reduced workload
gave 833 and 924 aligned allocation calls on both CPUs.
See `profiling/F268/{amd,intel}/trial1/`.
