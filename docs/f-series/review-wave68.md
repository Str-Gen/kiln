# F269–F272 · Typed GraphML

[Contracts](../graphml.md) · [Boost fixtures](../references.md#boostgraph-graphml-output) · [Verification](verification.md)

## Checking identities and XML

Boost and Kiln agreed on 2,145 key declarations, 513 nodes,
2,048 edges and 1,536 documents (44,800 lines). Native fixtures
also reject duplicate, late, foreign and wrong-scope keys. They
check invalid XML characters, escapes, omitted values and the
prefix left by every callback failure. The revised string writer
agreed with the scalar model at seven widths.

At `b307cbe`, AMD passed 1,489 unique exports, 768 runners
(3,248 tests), 766 examples, ten package and export checks,
69 portability jobs and 283 benchmark builds. At `6dbad14`, AMD
passed ten package and export checks and 70 portability jobs.
The new code also passed the node and document comparisons.
Intel passed the four focused pairs, build and packaged examples
at both revisions. See `profiling/blue0/dec29/{w68,w68opt}/`.

## Full document costs

Run the [driver](../../benchmarks/graphml.mojo) following the
[timing procedure](../references.md#graphml-timing-procedure).
Alternate binary order for four rounds with Boost once each
round, excluding the first round. Checksums and repetition
counts agreed for every case.

Median ± MAD in milliseconds for 16,387 vertices and 32,774 edges
includes all field formatting, XML output and buffer allocation.
Plain output took 1.56±0.002 on AMD and 3.79±0.037 on Intel.
Boost took 3.20±0.003 and 8.29±0.17. Numeric properties took
3.00±0.007 and 7.22±0.24 in Kiln, 7.94±0.013 and 17.0±0.22
in Boost.

| Host and text | Original | Scalar | Width 16 | Width 32 | Width 64 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| AMD sparse | 25.8±0.07 | 25.2±0.10 | 3.89±0.009 | 3.77±0.007 | 3.76±0.028 | 8.35±0.04 |
| AMD dense | 32.2±0.04 | 31.7±0.08 | 11.5±0.06 | 11.8±0.014 | 11.8±0.022 | 9.35±0.12 |
| Intel sparse | 60.7±0.09 | 60.6±0.10 | 8.69±0.13 | 8.54±0.08 | 8.45±0.15 | 15.1±0.17 |
| Intel dense | 75.6±0.50 | 75.3±0.23 | 26.2±0.11 | 26.1±0.12 | 26.7±0.30 | 19.1±0.19 |

The new path can skip full byte groups in both XML validation
and escaping. It falls back to checking Unicode scalars on
potentially forbidden characters. Ordered entity writes dominate
when every fifth byte needs escaping. Boost led in that case on
both hosts, including the seven-vertex inputs. Even on that small
graph a 257-byte sparsely escaped label gives enough full groups
for width 32 to cut total document time from 10.7 to 1.60 µs on
AMD and 25.8 to 3.83 µs on Intel relative to the revised scalar.

| Host | Revised build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.81 / 1.74 | 130,156 / 77,412 | 42,488 / 32,084 |
| Intel | 7.43 / 3.87 | 130,643 / 74,681 | 49,936 / 35,236 |

The earlier single-width driver used 88,292 and 88,851 text bytes
and built in 3.20 and 5.69 seconds. Repeating the same reduced
four-mode allocation probe once and twice gave 852 and 989 aligned
allocations on each host and revision. See
`profiling/F272/{amd,intel}/{trial1,trial2}/` and `paired1/` below them.
